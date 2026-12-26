#!/bin/sh
# The charger line of fastfetch; prints nothing when unplugged.
# Laptops do not report what they pull from the wall, so this shows what they
# do report: the most a USB-C charger offers, and what goes into the battery.
cd "${1:-/sys/class/power_supply}" || exit 0

num() { cat "$1" 2>/dev/null || echo 0; }

plugged=0
max=0
into=0
for d in *; do
    case $(num "$d/type") in
        Mains) [ "$(num "$d/online")" = 1 ] && plugged=1 ;;
        USB)
            [ "$(num "$d/online")" = 1 ] || continue
            plugged=1
            # microvolts x microamps, rounded to watts
            w=$((($(num "$d/voltage_max") * $(num "$d/current_max") + 500000000000) / 1000000000000))
            [ "$w" -gt "$max" ] && max=$w ;;
        Battery)
            # Not the battery of a mouse or keyboard
            [ "$(num "$d/scope")" != Device ] && [ "$(num "$d/status")" = Charging ] || continue
            if [ -e "$d/power_now" ]; then uw=$(num "$d/power_now")
            else uw=$(($(num "$d/voltage_now") * $(num "$d/current_now") / 1000000))
            fi
            into=$((into + (uw + 500000) / 1000000)) ;;
    esac
done
[ "$plugged" = 1 ] || exit 0

text="plugged in"
[ "$max" -gt 0 ] && text="up to $max W"
[ "$into" -gt 0 ] && text="$text, $into W into the battery"
echo "$text"
