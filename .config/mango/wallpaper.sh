#!/bin/sh
# Pick a wallpaper from ~/.config/wallpapers with fuzzel and show it with swaybg.
#
# Usage:
#   sh wallpaper.sh            pick from a menu (the "Wallpaper" fuzzel entry)
#   sh wallpaper.sh restore    show the last pick (run by mango at startup)
#
# The pick is remembered in ~/.local/state/wallpaper. "none (black)" turns the
# wallpaper off and leaves mango's plain black background. "random" shows another
# one each time mango starts.

set -eu

DIR="$HOME/.config/wallpapers"
STATE="$HOME/.local/state/wallpaper"
DEFAULT="laptop.png"
NONE="none (black)"
RANDOM_PICK="random (new one every start)"

list() { ls "$DIR" | grep -iE '\.(png|jpe?g|webp)$'; }

if [ "${1:-}" = restore ]; then
    name=$(cat "$STATE" 2>/dev/null || echo "$DEFAULT")
    [ "$name" = "$NONE" ] || [ "$name" = "$RANDOM_PICK" ] || [ -f "$DIR/$name" ] || name=$DEFAULT
else
    name=$( { echo "$RANDOM_PICK"; echo "$NONE"; list; } \
        | fuzzel --dmenu --prompt "wallpaper: " --minimal-lines --lines=14 --width=34) || exit 0
    [ -n "$name" ] || exit 0
    mkdir -p "$(dirname "$STATE")"
    printf '%s\n' "$name" > "$STATE"
fi

[ "$name" = "$RANDOM_PICK" ] && name=$(list | shuf -n 1)

pkill -x swaybg 2>/dev/null || true
[ "$name" = "$NONE" ] && exit 0
setsid -f swaybg -m fill -i "$DIR/$name" >/dev/null 2>&1
