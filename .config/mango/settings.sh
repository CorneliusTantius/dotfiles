#!/bin/sh
# The settings in one menu (the "Settings" fuzzel entry).

set -eu

here="$HOME/.config/mango"
popup() { exec kitty -c ~/.config/kitty/popup.conf --class=popup "$@"; }

choice=$(printf '%s\n' wallpaper monitor sound wi-fi bluetooth screenshot shortcuts power \
    | fuzzel --dmenu --prompt "settings: " --minimal-lines --lines=8) || exit 0

case $choice in
    wallpaper)  exec sh "$here/wallpaper.sh" ;;
    monitor)    exec sh "$here/monitor-layout.sh" ;;
    sound)      popup wiremix --tab output --mouse ;;
    wi-fi)      popup sh -c 'command -v wlctl >/dev/null && exec wlctl || exec nmtui' ;;
    bluetooth)  popup bluetui ;;
    screenshot) exec sh "$here/screenshot.sh" ;;
    shortcuts)  exec python3 "$here/shortcuts.py" ;;
    power)      exec sh "$here/power.sh" ;;
esac
