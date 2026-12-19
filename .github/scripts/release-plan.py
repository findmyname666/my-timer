"""Resolve a stable tag or reserve the matching packaging commit."""

import json
import os
from pathlib import Path
import re
import subprocess


SPEC = "rpm/harbour-my-timer.spec"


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


if __name__ == "__main__":
    package = stable_plan(git("rev-parse", "HEAD"), os.environ["GITHUB_REF_NAME"])
    with Path(os.environ["GITHUB_OUTPUT"]).open("a") as out:
        print("packages=" + json.dumps([package], separators=(",", ":")), file=out)
