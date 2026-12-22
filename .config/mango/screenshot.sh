#!/bin/sh
# Pick a screenshot action from fuzzel (the "Screenshot" fuzzel entry).
# Area shots use slurp; "copy" goes to the clipboard, "save" to ~/Pictures/Screenshots.

set -eu

DIR="$HOME/Pictures/Screenshots"
copy="copy to clipboard"
save="save to file"

choice=$(printf '%s\n' "area: $copy" "area: $save" "screen: $copy" "screen: $save" \
    | fuzzel --dmenu --prompt "screenshot: " --minimal-lines --lines=4) || exit 0
[ -n "$choice" ] || exit 0

# Let the menu close before grabbing the screen
sleep 0.3

geom=
case $choice in area:*) geom=$(slurp) || exit 0 ;; esac

case $choice in
    *"$copy") grim ${geom:+-g "$geom"} - | wl-copy ;;
    *) mkdir -p "$DIR"
       file="$DIR/screenshot-$(date +%F-%H%M%S).png"
       grim ${geom:+-g "$geom"} "$file"
       notify-send -a screenshot "Screenshot saved" "$file" 2>/dev/null || true ;;
esac
