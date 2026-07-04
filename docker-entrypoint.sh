#!/bin/sh
# ============================================================================
# Container entrypoint.
#
# This does NOT touch the application code. It only prepares two things the
# unmodified code assumes exist on a real Windows desktop:
#
#   1. A display server - `engine/features.py` and `engine/auth/recoganize.py`
#      import pyautogui at module load time, and pyautogui requires a
#      reachable X display to import cleanly on Linux.
#
#   2. An audio sink - `main.py` calls playAssistantSound() (playsound)
#      unconditionally on startup with no try/except, so without *some*
#      working audio output the app would crash before the web server ever
#      starts.
#
# Both are best-effort shims for running a Windows desktop app in a headless
# Linux container. See DOCKER_README.md for details and limitations.
# ============================================================================

set -e

# Start a virtual framebuffer X display in the background
Xvfb :99 -screen 0 1280x1024x24 -nolisten tcp &
XVFB_PID=$!

# Give Xvfb a brief moment to bind before anything tries to connect
sleep 1

# Start pulseaudio as a system-less daemon with a dummy null sink so
# playsound() has somewhere to write audio instead of erroring out
pulseaudio -D --exit-idle-time=-1 --disallow-exit >/tmp/pulseaudio.log 2>&1 || true
pactl load-module module-null-sink sink_name=dummy_output >/tmp/pactl.log 2>&1 || true

cleanup() {
    kill "$XVFB_PID" 2>/dev/null || true
}
trap cleanup EXIT

exec "$@"
