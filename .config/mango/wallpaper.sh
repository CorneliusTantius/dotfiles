#!/bin/sh
# Pick a wallpaper from ~/.config/wallpapers with fuzzel and show it with swaybg.
#
# Usage:
#   sh wallpaper.sh            pick from a menu (the "Wallpaper" fuzzel entry)
#   sh wallpaper.sh restore    show the last pick (run by mango at startup)
#
# The pick is remembered in ~/.cache/wallpaper. "none (black)" turns the
# wallpaper off and leaves mango's plain black background.

set -eu

DIR="$HOME/.config/wallpapers"
STATE="$HOME/.cache/wallpaper"
DEFAULT="wallhaven-l85dqy.png"
NONE="none (black)"

if [ "${1:-}" = restore ]; then
    name=$(cat "$STATE" 2>/dev/null || echo "$DEFAULT")
    [ "$name" = "$NONE" ] || [ -f "$DIR/$name" ] || name=$DEFAULT
else
    name=$( { echo "$NONE"; ls "$DIR" | grep -iE '\.(png|jpe?g|webp)$'; } \
        | fuzzel --dmenu --prompt "wallpaper: " --minimal-lines --lines=12) || exit 0
    [ -n "$name" ] || exit 0
    mkdir -p "$(dirname "$STATE")"
    printf '%s\n' "$name" > "$STATE"
fi

pkill -x swaybg 2>/dev/null || true
[ "$name" = "$NONE" ] && exit 0
setsid -f swaybg -m fill -i "$DIR/$name" >/dev/null 2>&1
