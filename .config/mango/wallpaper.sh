#!/bin/sh
# Pick a wallpaper from ~/.config/wallpapers with fuzzel and show it with swaybg.
#
# Usage:
#   sh wallpaper.sh            pick from a menu (the "Wallpaper" fuzzel entry)
#   sh wallpaper.sh restore    show the last pick (run by mango at startup)
#
# The pick is remembered in ~/.cache/wallpaper.

set -eu

DIR="$HOME/.config/wallpapers"
STATE="$HOME/.cache/wallpaper"
DEFAULT="wallhaven-l85dqy.png"

if [ "${1:-}" = restore ]; then
    name=$(cat "$STATE" 2>/dev/null || echo "$DEFAULT")
    [ -f "$DIR/$name" ] || name=$DEFAULT
else
    name=$(ls "$DIR" | grep -iE '\.(png|jpe?g|webp)$' \
        | fuzzel --dmenu --prompt "wallpaper: " --minimal-lines --lines=12) || exit 0
    [ -n "$name" ] || exit 0
    mkdir -p "$(dirname "$STATE")"
    printf '%s\n' "$name" > "$STATE"
fi

pkill -x swaybg 2>/dev/null || true
setsid -f swaybg -m fill -i "$DIR/$name" >/dev/null 2>&1
