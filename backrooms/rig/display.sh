#!/usr/bin/env bash
# A hidden display for the test client. It prints the name of its socket.
set -eu
export WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=gles2 XDG_RUNTIME_DIR=/run/user/$(id -u)
unset WAYLAND_DISPLAY DISPLAY SWAYSOCK HYPRLAND_INSTANCE_SIGNATURE
exec sway --unsupported-gpu -c "$(cd "$(dirname "$0")" && pwd)/display.conf"
