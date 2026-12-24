#!/usr/bin/env bash
# EBoatHMI X11 Kiosk Session for YPC (1024x768, Intel HD 620)
set -u

APP_DIR="${EBOAT_APP_DIR:-$HOME/EBoat_UI/build-linux}"
APP_BIN="$APP_DIR/appEBoatHMI"
QT_ROOT="${EBOAT_QT_ROOT:-/opt/Qt/6.8.3/gcc_64}"
EXIT_MARKER="$HOME/.eboat_exit_to_desktop"

rm -f "$EXIT_MARKER"

# Disable screensaver & display power-off
xset s off 2>/dev/null || true
xset -dpms 2>/dev/null || true
xset s noblank 2>/dev/null || true

# Ensure 1024x768 on primary connected display
PRIMARY_OUT="$(xrandr --query 2>/dev/null | awk '/ connected/{print $1; exit}')"
if [ -n "$PRIMARY_OUT" ]; then
    xrandr --output "$PRIMARY_OUT" --mode 1024x768 --rate 60 2>/dev/null \
        || xrandr --output "$PRIMARY_OUT" --mode 1024x768 2>/dev/null || true
fi

# Minimal window manager & hide idle cursor for touchscreen
openbox &
if command -v unclutter >/dev/null 2>&1; then
    unclutter -idle 2 -root &
fi

export PATH="$QT_ROOT/bin:$PATH"
export LD_LIBRARY_PATH="$QT_ROOT/lib:${LD_LIBRARY_PATH:-}"
export QT_PLUGIN_PATH="$QT_ROOT/plugins"
export QML2_IMPORT_PATH="$QT_ROOT/qml"
export QT_QPA_PLATFORM="xcb"
export QT_SCALE_FACTOR="1"
export QT_AUTO_SCREEN_SCALE_FACTOR="0"
export QTWEBENGINE_DISABLE_SANDBOX="1"

while true; do
    "$APP_BIN" --kiosk --allow-system-power >> "$HOME/eboat_kiosk.log" 2>&1 || true
    if [ -f "$EXIT_MARKER" ]; then
        rm -f "$EXIT_MARKER"
        # Drop cleanly to technician terminal/desktop session
        exec x-terminal-emulator 2>/dev/null || exec xterm 2>/dev/null || break
    fi
    sleep 1
done
