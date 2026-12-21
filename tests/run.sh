#!/usr/bin/env bash
set -euo pipefail

build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
g++ -std=c++14 -Wall -Wextra -Werror src/session.cpp tests/session.cpp -o "$build/session-test"
"$build/session-test"

moc src/timer.h -o "$build/moc_timer.cpp"
g++ -std=c++14 -Wall -Wextra -Werror -fPIC src/session.cpp src/timer.cpp \
    "$build/moc_timer.cpp" tests/profiles.cpp $(pkg-config --cflags --libs Qt5Core) \
    -o "$build/profile-test"

# Only the application's private config directory survives a Sailjail restart.
export XDG_CONFIG_HOME="$build/config"
"$build/profile-test" save
"$build/profile-test" recover "$XDG_CONFIG_HOME/org.mytimer/MyTimer/settings.conf"

# Also exercise migration from the old default QSettings path when readable.
mkdir -p "$build/legacy/org.mytimer"
cp "$XDG_CONFIG_HOME/org.mytimer/MyTimer/settings.conf" "$build/legacy/org.mytimer/MyTimer.conf"
XDG_CONFIG_HOME="$build/legacy" "$build/profile-test" migrate
mv "$build/legacy/org.mytimer/MyTimer.conf" "$build/legacy-backup.conf"
XDG_CONFIG_HOME="$build/legacy" "$build/profile-test" restore
XDG_CONFIG_HOME="$build/legacy" "$build/profile-test" deleted

mkdir -p "$build/relaunch/org.mytimer"
mv "$XDG_CONFIG_HOME/org.mytimer/MyTimer" "$build/relaunch/org.mytimer/"
export XDG_CONFIG_HOME="$build/relaunch"
"$build/profile-test" restore
"$build/profile-test" deleted

"$build/profile-test" retry
