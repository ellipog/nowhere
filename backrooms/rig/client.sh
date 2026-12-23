#!/usr/bin/env bash
# Starts the test client on the hidden display, wayland-2 unless RIG_DISPLAY names another. Its arguments go to Gradle, such as -Pworld=backrooms.
set -eu
export WAYLAND_DISPLAY=${RIG_DISPLAY:-wayland-2} SDL_VIDEODRIVER=wayland SDL_VIDEO_DRIVER=wayland XDG_RUNTIME_DIR=/run/user/$(id -u)
unset DISPLAY
cd "$(dirname "$0")" || exit 1
exec ./gradlew --no-daemon --console=plain runClient "$@"
