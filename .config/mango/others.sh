#!/bin/sh
# Apps that are hardly ever opened (the "Others" fuzzel entry).
# Each has a small file in ~/.local/share/applications with "X-Others=true",
# which hides it from the launcher. Copy one, named after the app's own .desktop
# file, to move another app here; remove it to bring the app back.

set -eu

list() {
    for file in $(grep -lsx 'X-Others=true' "$HOME"/.local/share/applications/*.desktop); do
        app=/usr/share/applications/$(basename "$file")
        [ -f "$app" ] || continue
        printf '%s\t%s\n' "$(sed -n 's/^Name=//p' "$app" | head -n 1)" "$app"
    done | sort -f
}

apps=$(list)
[ -n "$apps" ] || { notify-send "Others" "None of these apps are installed."; exit 0; }

name=$(printf '%s\n' "$apps" | cut -f 1 \
    | fuzzel --dmenu --prompt "others: " --minimal-lines --lines=14) || exit 0
app=$(printf '%s\n' "$apps" | awk -F '\t' -v name="$name" '$1 == name { print $2; exit }')
[ -n "$app" ] && exec gio launch "$app"
