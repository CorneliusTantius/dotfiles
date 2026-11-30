#!/bin/bash
# Terminal brightness control, opened from the Waybar brightness pill.
# Never goes fully dark: brightnessctl -n1 keeps it above 0.
# Keys: Left/Right or h/l = -/+5%, Down/Up or j/k = -/+1%,
#       1-9 = 10-90%, 0 = 100%, q or Esc = close.

get() {
    echo $(( $(brightnessctl get) * 100 / $(brightnessctl max) ))
}

set_to() {
    brightnessctl -q -n1 set "$1" >/dev/null
}

draw() {
    pct=$(get)
    width=$(( $(tput cols) - 12 ))
    (( width < 10 )) && width=10
    filled=$(( pct * width / 100 ))
    bar=$(printf '%*s' "$filled" '' | tr ' ' '#')
    rest=$(printf '%*s' $(( width - filled )) '' | tr ' ' '.')
    # Red for the filled part, grey for the rest, like the rest of the rice.
    printf '\033[H\033[2J\n  BRIGHTNESS  %3d%%\n\n  \033[31m%s\033[90m%s\033[0m\n\n' "$pct" "$bar" "$rest"
    printf '  \033[90m</> 5%%   v/^ 1%%   1-9,0 set   q quit\033[0m'
}

tput civis
trap 'tput cnorm; printf "\033[0m\n"' EXIT
trap draw WINCH

draw
while IFS= read -rsn1 key; do
    if [[ $key == $'\e' ]]; then
        # An arrow key sends Esc [ X; a lone Esc closes the window.
        read -rsn2 -t 0.05 rest || exit 0
        key=$rest
    fi
    case $key in
        '[C'|l) set_to 5%+ ;;
        '[D'|h) set_to 5%- ;;
        '[A'|k) set_to 1%+ ;;
        '[B'|j) set_to 1%- ;;
        [1-9])  set_to "${key}0%" ;;
        0)      set_to 100% ;;
        q)      exit 0 ;;
    esac
    draw
done
