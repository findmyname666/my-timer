"""Resolve a stable tag or reserve a candidate for a merged application PR."""

import json
import os
from pathlib import Path
import re
import subprocess


SPEC = "rpm/harbour-my-timer.spec"
APP_PATHS = ("src/", "qml/", "rpm/", "sounds/", "icons/")
APP_FILES = {"harbour-my-timer.pro", "harbour-my-timer.desktop", "LICENSE"}


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def api(path, payload=None, paginate=False):
    command = ["gh", "api", f"repos/{os.environ['GITHUB_REPOSITORY']}/{path}"]
    if payload is None:
        if paginate:
            pages = json.loads(subprocess.check_output(
                [*command, "--paginate", "--slurp"], text=True
            ))
            return [item for page in pages for item in page]
        return json.loads(subprocess.check_output(command, text=True))
    return json.loads(subprocess.check_output(
        [*command, "--input", "-"], input=json.dumps(payload), text=True
    ))


def spec_fields(revision):
    spec = subprocess.check_output(["git", "show", f"{revision}:{SPEC}"], text=True)
    version = re.search(r"^Version:\s+(\d+\.\d+\.\d+)$", spec, re.M)[1]
    release = re.search(r"^Release:[ \t]+(\S+)$", spec, re.M)[1]
    return spec, version, release


def stable_plan(revision, ref_name):
    _, version, release = spec_fields(revision)
    if release != "1" or ref_name != f"v{version}-1":
        raise ValueError(f"Stable release requires RPM Release 1 and tag v{version}-1")
    return {"tag": ref_name, "revision": revision}


def candidate_tag(revision):
    _, version, _ = spec_fields(revision)
    sequence = git("rev-list", "--first-parent", "--count", revision)
    return f"v{version}-0.rc.{sequence}"


def with_release(spec, release):
    updated, count = re.subn(
        r"^Release:[^\n]*", f"Release: {release}", spec, flags=re.M
    )
    if count != 1:
        raise ValueError(f"Expected one Release field in {SPEC}")
    return updated


def packaging_tree(revision, release):
    spec, _, _ = spec_fields(revision)
    return api("git/trees", {
        "base_tree": git("rev-parse", revision + "^{tree}"),
        "tree": [{"path": SPEC, "mode": "100644", "type": "blob",
                  "content": with_release(spec, release)}],
    })["sha"]


def reserve_tag(revision, tag, tree, message):
    refs = api(f"git/matching-refs/tags/{tag}")
    ref_name = f"refs/tags/{tag}"
    if any(ref["ref"] == ref_name for ref in refs):
        packaged = api(f"commits/refs/tags/{tag}")
        verified = (
            [parent["sha"] for parent in packaged["parents"]] == [revision]
            and packaged["commit"]["tree"]["sha"] == tree
        )
        if not verified:
            raise ValueError(f"Tag {tag} already points to another build")
        return packaged["sha"]

    identity = {"name": "github-actions[bot]", "email": "41898282+github-actions[bot]@users.noreply.github.com",
                "date": git("show", "-s", "--format=%cI", revision)}
    packaged = api("git/commits", {
        "message": message,
        "parents": [revision], "tree": tree, "author": identity, "committer": identity,
    })["sha"]
    try:
        api("git/refs", {"ref": ref_name, "sha": packaged})
    except subprocess.CalledProcessError:
        # A concurrent workflow may have reserved the same tag.
        if api(f"commits/refs/tags/{tag}")["sha"] != packaged:
            raise
    return packaged


def package_candidate(revision, number, tag):
    release = tag.split("-", 1)[1]
    tree = packaging_tree(revision, release)
    packaged = reserve_tag(revision, tag, tree, f"Package PR #{number} as {tag}")
    return {"tag": tag, "revision": packaged}


def candidates(head):
    history = []
    for revision in git("rev-list", "--first-parent", head).splitlines():
        installed = subprocess.run(
            ["git", "cat-file", "-e", f"{revision}:.github/scripts/release-plan.py"],
            stderr=subprocess.DEVNULL,
        ).returncode == 0
        if not installed:
            break
        history.append(revision)

    published = {entry["tag_name"] for entry in api("releases?per_page=100", paginate=True)
                 if not entry["draft"]}
    pulls = {
        pr["merge_commit_sha"]: pr["number"]
        for pr in api("pulls?state=closed&base=main&per_page=100", paginate=True)
        if pr["merged_at"]
    }
    packages = []
    for revision in reversed(history):
        if revision not in pulls:
            continue
        tag = candidate_tag(revision)
        if tag in published:
            continue
        number = pulls[revision]
        files = api(f"pulls/{number}/files?per_page=100", paginate=True)
        paths = {path for file in files for path in (file["filename"], file.get("previous_filename", ""))}
        if any(path in APP_FILES or path.startswith(APP_PATHS) for path in paths):
            packages.append(package_candidate(revision, number, tag))
    return packages


if __name__ == "__main__":
    head = git("rev-parse", "HEAD")
    if os.environ["GITHUB_REF_TYPE"] == "tag":
        packages = [stable_plan(head, os.environ["GITHUB_REF_NAME"])]
    else:
        packages = candidates(head)
    with Path(os.environ["GITHUB_OUTPUT"]).open("a") as out:
        print("packages=" + json.dumps(packages, separators=(",", ":")), file=out)
