# My Timer

My Timer is an offline interval timer for Sailfish OS. The default session has
15 seconds of preparation, 30 five-minute work rounds, and 30 seconds of rest
between rounds. Work cues default to 50% and 80% elapsed. Add or remove cues
as needed, or remove all of them to hear only the round start and end sounds.
Tap a sound name to choose and preview it.
Tap Preparation, Round length, or Rest between rounds to edit minutes and
seconds in separate fields, then accept the duration.
With zero rest, the round-end sound also starts the next round.
The app remembers your most recent valid setup. To reuse a setup by name,
pull down and choose **Save as profile**. Choose **Profiles** to load a saved
setup. Edits are saved to the current setup, and **Update profile** applies
them to the selected profile. To delete a profile, long-press its name.

Use the Home cover to check the current phase and remaining time or to start,
pause, and resume the timer. While the phone is locked, Sailfish notification
settings control the visibility of the phase and its scheduled end time.

## Build and test

Run the timer tests with a standard C++14 compiler.

```sh
c++ -std=c++14 -Wall -Wextra -Werror src/session.cpp tests/session.cpp -o /tmp/my-timer-tests
/tmp/my-timer-tests
```

For Sailfish, build with `sfdk build` from the repository root with the
appropriate architecture selected. GitHub Actions also builds packages for
aarch64 and armv7hl. A PR merged into `main` that changes the app or its
packaging gets a candidate tag of the form `v0.1.0-0.rc.N`. The tag points to
the merge result with the RPM release set to `0.rc.N`. GitHub publishes a
prerelease after both builds pass, with matching source, checksums and RPM
attestations. The Sailfish app template runs the prerelease process using
`.github/sailfish-release.json`. Run **Actions → Prerelease → Run workflow** to
preview unpublished candidates for `main`.

Repository administrators can promote a tested candidate from **Actions →
Promote a release candidate → Run workflow** on the default branch. Enter the
candidate tag and leave **Preview** selected to see the stable tag and changelog
in the run summary. Clear **Preview** on a new run to publish. The workflow
sets the RPM release to `1`, rebuilds and attests the RPMs, and publishes the
stable tag, for example `v0.1.0-1`. To retry a failed promotion, run all jobs or
start a new run so GitHub checks administrator permissions again. Bump the RPM
version before starting the next candidate cycle.

Stable release notes cover changes since the previous published stable release.
The first stable release uses GitHub’s cumulative notes. Candidates compare
against the previous published candidate for the same version, or the previous
stable release at the start of a new cycle.

### RPM provenance v1

The release workflow builds the RPMs from the `revision` of the release `tag`
in the specified `repository`. The attestation records the workflow that
started the build and identifies the commit actually packaged as a resolved
dependency. Use the GitHub CLI to verify the RPM and read that dependency.

```sh
gh attestation verify ./your-package.rpm --repo findmyname666/my-timer \
  --signer-workflow findmyname666/sailfish-app-template/.github/workflows/attest-rpm.yml \
  --format json --jq '.[].verificationResult.statement.predicate.buildDefinition.resolvedDependencies[]'
```

For releases published with this workflow, compare the dependency's tag and
Git commit to the release you intended to install. For earlier candidates, use
`--signer-workflow findmyname666/my-timer/.github/workflows/publish.yml`.
Those attestations recorded the commit that triggered GitHub Actions, which
can differ from the packaged commit.

## Sound recordings

- The default round start and end sounds use single- and triple-strike excerpts of [Boxing Bell Signals](https://freesound.org/people/Mateusz_Chenc/sounds/520998/) by Mateusz_Chenc.
- The default first cue uses [Desk Bell](https://freesound.org/people/ChrisGrundlingh/sounds/765637/) by ChrisGrundlingh.
- The default second cue uses two strikes of [Bell Single 01](https://freesound.org/people/RP1312/sounds/350616/) by RP1312.
- Chime uses `bell_ding1.wav` from [Bell dings/chimes](https://opengameart.org/content/bell-dingschimes) by PWL.
- Snare hit uses [An Interesting Snare Drum Sound](https://opengameart.org/content/an-interesting-snare-drum-sound) by Spring Spring.
- Steam whistle uses an excerpt of `steamwhistle_0.wav` from [Steam whistle](https://lpc.opengameart.org/content/steam-whistle) by bart.

All recordings are CC0. The excerpts are mono WAVs and end with one
second of silence. My Timer marks playback as alarm audio so Sailfish can apply
its audio policy while the cue plays. Test music ducking and output routing on
the actual device and player.

Regenerate the original app icons with `python3 assets/generate.py`.

## Device checks

Start music, run a session of at least two rounds including one five-minute
round, and lock the phone. Check that the start, work and end cues play once
through the selected audio output and that the music continues. Repeat with
Bluetooth. Wake the screen to check phase notifications, and use the Home cover
to pause and resume. Check that the final end cue plays without a trailing rest.
