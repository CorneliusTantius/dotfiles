#!/bin/sh
# Pick a screenshot or recording action from fuzzel ("Settings" in fuzzel).
# Area shots use slurp; "copy" goes to the clipboard, "save" to ~/Pictures/Screenshots.

set -eu

DIR="$HOME/Pictures/Screenshots"
copy="copy to clipboard"
save="save to file"

if pgrep -x wf-recorder >/dev/null; then record="stop recording"
else record=$(printf '%s\n' "record area" "record screen" "record screen with sound"); fi

choice=$(printf '%s\n' "area: $copy" "area: $save" "screen: $copy" "screen: $save" "$record" \
    | fuzzel --dmenu --prompt "screenshot: " --minimal-lines --lines=7) || exit 0
[ -n "$choice" ] || exit 0

# Let the menu close before grabbing the screen
sleep 0.3

case $choice in
    "record area") exec sh ~/.config/mango/record.sh area ;;
    "record screen") exec sh ~/.config/mango/record.sh screen ;;
    "record screen with sound") exec sh ~/.config/mango/record.sh sound ;;
    "stop recording") exec pkill -INT -x wf-recorder ;;
esac

geom=
case $choice in area:*) geom=$(slurp) || exit 0 ;; esac

case $choice in
    *"$copy") grim ${geom:+-g "$geom"} - | wl-copy ;;
    *) mkdir -p "$DIR"
       file="$DIR/screenshot-$(date +%F-%H%M%S).png"
       grim ${geom:+-g "$geom"} "$file"
       notify-send -a screenshot "Screenshot saved" "$file" 2>/dev/null || true ;;
esac
