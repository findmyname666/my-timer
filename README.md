# My Timer

My Timer is an offline interval timer for Sailfish OS. The default session has
15 seconds of preparation, 30 five-minute work rounds, and 30 seconds of rest
between rounds. The two editable work cues default to 50% and 80% elapsed.
With zero rest, the round-end bell also starts the next round.
The app remembers the last setup used to start a session.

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
aarch64 and armv7hl. Tags matching the package version, such as `v0.1.0`,
publish the RPMs, their checksums, and build attestations.

The sounds and icons are generated from the original artwork and tone synthesis
in `assets/generate.py`. Regenerate them with `python3 assets/generate.py`.

## Device checks

Start music, run a session of at least two rounds including one five-minute
round, and lock the phone. Check that the start, work and end cues play once
through the selected audio output and that the music continues. Repeat with
Bluetooth. Wake the screen to check phase notifications, and use the Home cover
to pause and resume. Check that the final end cue plays without a trailing rest.
