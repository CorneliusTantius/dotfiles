#!/bin/sh
# Sleep, log out, restart or shut down, picked from fuzzel (Super+Esc or the "Power" fuzzel entry).

set -eu

choice=$(printf '%s\n' "Sleep" "Log out" "Restart" "Shut down" \
    | fuzzel --dmenu --prompt "power: " --minimal-lines --lines=4) || exit 0

case $choice in
    "Sleep")     systemctl suspend ;;
    "Log out")   mmsg dispatch quit ;;
    "Restart")   systemctl reboot ;;
    "Shut down") systemctl poweroff ;;
esac
