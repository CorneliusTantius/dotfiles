#!/bin/sh
# Volume and brightness keys: change the level, then show it for a moment
# (the look is [app-name=level] in mako/config).
#   level.sh volume 5%+ | mute | mic | brightness 5%-

set -eu

show() { # text, percent
    notify-send -a level -h string:x-canonical-private-synchronous:level ${2:+-h "int:value:$2"} "$1" 2>/dev/null || true
}

show_volume() {
    state=$(wpctl get-volume @DEFAULT_AUDIO_SINK@)
    percent=$(echo "$state" | awk '{ printf "%.0f", $2 * 100 }')
    case $state in
        *MUTED*) show "Muted" 0 ;;
        *) show "Volume  $percent%" "$percent" ;;
    esac
}

case $1 in
    volume) wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ "$2"; show_volume ;;
    mute)   wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; show_volume ;;
    mic)    wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
            case $(wpctl get-volume @DEFAULT_AUDIO_SOURCE@) in
                *MUTED*) show "Microphone off" "" ;;
                *) show "Microphone on" "" ;;
            esac ;;
    brightness)
            percent=$(brightnessctl -m set "$2" | cut -d, -f4)
            show "Brightness  $percent" "${percent%\%}" ;;
esac
