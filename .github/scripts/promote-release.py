"""Plan a stable My Timer release from a tested candidate."""
import os
from pathlib import Path
import re
import runpy
import subprocess


packaging = runpy.run_path(str(Path(__file__).with_name("release-plan.py")))
api = packaging["api"]
git = packaging["git"]
spec_fields = packaging["spec_fields"]
SPEC = packaging["SPEC"]


def previous_stable(version):
    target = tuple(map(int, version.split(".")))
    prior = []
    for release in api("releases?per_page=100", paginate=True):
        if release["draft"] or release["prerelease"]:
            continue
        match = re.fullmatch(r"v(\d+\.\d+\.\d+)-([1-9]\d*)", release["tag_name"])
        if match:
            key = tuple(map(int, match[1].split(".")))
            if key < target:
                prior.append((key, int(match[2]), release["tag_name"]))
    return max(prior)[2] if prior else None


def verify_packaging(revision, parent, release):
    if git("rev-list", "--parents", "-n", "1", revision).split() != [revision, parent]:
        raise ValueError("The packaging commit must have exactly the expected source parent")
    paths = git("diff", "--name-only", "-z", "--no-renames", parent, revision)
    if paths not in ("", f"{SPEC}\0"):
        raise ValueError("The packaging commit changes files outside the RPM spec")
    parent_spec, _, _ = spec_fields(parent)
    with_release = packaging["with_release"]
    expected = with_release(parent_spec, release).encode()
    actual = subprocess.check_output(["git", "show", f"{revision}:{SPEC}"])
    if actual != expected or not git("ls-tree", revision, "--", SPEC).startswith("100644 "):
        raise ValueError("The RPM spec differs from the expected packaging")


def prepare(env):
    candidate = env["CANDIDATE_TAG"]
    match = re.fullmatch(r"v(\d+\.\d+\.\d+)-(0\.rc\.\d+)", candidate)
    if not match:
        raise ValueError("Enter a candidate tag of the form v0.1.0-0.rc.8")

    release = api(f"releases/tags/{candidate}")
    if release["draft"] or not release["prerelease"]:
        raise ValueError("The candidate must be a published prerelease")

    revision = api(f"commits/refs/tags/{candidate}")["sha"]
    if git("rev-parse", f"refs/tags/{candidate}^{{commit}}") != revision:
        raise ValueError("The candidate tag changed after checkout")
    version, rpm_release = match.groups()
    _, spec_version, spec_release = spec_fields(revision)
    if (spec_version, spec_release) != (version, rpm_release):
        raise ValueError(f"The RPM spec does not match {candidate}")
    source = git("rev-parse", f"{revision}^")
    verify_packaging(revision, source, rpm_release)
    if subprocess.run(["git", "merge-base", "--is-ancestor", source, "HEAD"]).returncode != 0:
        raise ValueError("The candidate source must belong to the default branch history")

    tag = f"v{version}-1"
    refs = api(f"git/matching-refs/tags/{tag}")
    stable = None
    if any(entry["ref"] == f"refs/tags/{tag}" for entry in refs):
        stable = api(f"commits/refs/tags/{tag}")["sha"]
        verify_packaging(stable, revision, "1")

    if env["PREVIEW"] == "true":
        fields = {"tag_name": tag, "target_commitish": stable or revision}
        previous = previous_stable(version)
        if previous:
            fields["previous_tag_name"] = previous
        notes = api("releases/generate-notes", fields)
        with Path(env["GITHUB_STEP_SUMMARY"]).open("a") as summary:
            print(f"## Preview of {tag}\n\nCandidate `{candidate}` at `{revision}`\n\n"
                  f"{notes['body']}", file=summary)
        return

    if stable is None:
        tree = packaging["packaging_tree"](revision, "1")
        stable = packaging["reserve_tag"](revision, tag, tree, f"Promote {candidate} to {tag}")
    with Path(env["GITHUB_OUTPUT"]).open("a") as out:
        print(f"tag={tag}\nrevision={stable}", file=out)


if __name__ == "__main__":
    prepare(os.environ)
