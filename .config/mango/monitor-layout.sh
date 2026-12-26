#!/bin/sh
# Configure the built-in screen and the external monitor from one menu.
#
# Usage:
#   sh monitor-layout.sh                    pick an action from a menu
#   sh monitor-layout.sh resolution [size]  e.g. 1920x1080
#   sh monitor-layout.sh refresh [rate]     refresh rate only
#   sh monitor-layout.sh layout [side]      move the external monitor (top/left/right/bottom)
#   sh monitor-layout.sh toggle-main        turn the built-in screen on or off
#   sh monitor-layout.sh toggle-ext         turn the external monitor on or off
#   sh monitor-layout.sh watch              started by mango: turns the built-in screen
#                                           back on when the last other one is unplugged
#   add --dry-run to print the config instead of applying it
#
# The menu only shows what makes sense: with one screen there is nothing to
# place or to turn off, and no screen to choose.
#
# Writes ~/.config/mango/monitor.conf (loaded by config.conf through
# source_optional) and reloads mango.
#
# mango rejects a monitor_rule that sets width without height and refresh, so a
# mode is always written as the whole width,height,refresh trio.

set -eu

CONF="$HOME/.config/mango/monitor.conf"
action=""
choice=""
dry=0
for arg in "$@"; do
    case $arg in
        --dry-run) dry=1 ;;
        resolution|refresh|layout|toggle-main|toggle-ext|rescue|watch) action=$arg ;;
        *) choice=$arg ;;
    esac
done

pick() {
    # Pick from stdin; prints nothing when cancelled.
    fuzzel --dmenu --prompt "$1: " --minimal-lines --lines=12 || true
}

# Rewrite monitor.conf: ensure a rule exists for each name, then override fields.
# argv: name=value pairs, e.g. eDP-1=width:1920,height:1200,refresh:60,x:0,y:0
edit_conf() {
    python3 - "$CONF" "$@" <<'EOF'
import re, sys
conf, *specs = sys.argv[1:]
try:
    lines = [l for l in open(conf).read().splitlines() if l.startswith("monitor_rule=")]
except OSError:
    lines = []
rules = []  # [(name_regex, {field: value})]
for line in lines:
    kv = dict(f.split(":", 1) for f in line[len("monitor_rule="):].split(",") if ":" in f)
    rules.append([kv.pop("name", ""), kv])

for spec in specs:
    name, fields = spec.split("=", 1)
    new = dict(f.split(":", 1) for f in fields.split(",") if ":" in f)
    for rule in rules:
        if re.fullmatch(rule[0], name):
            rule[1].update(new)
            break
    else:
        rules.append([f"^{name}$", new])

for name, kv in rules:
    print("monitor_rule=" + ",".join([f"name:{name}"] + [f"{k}:{v}" for k, v in kv.items()]))
EOF
}

apply_conf() {
    if [ "$dry" -eq 1 ]; then
        printf '%s\n' "$1"
        return 0
    fi
    mkdir -p "$(dirname "$CONF")"
    printf '%s\n' "$1" > "$CONF"
    mmsg dispatch reload_config >/dev/null
    echo "Updated $CONF."
}

# Output state as JSON; empty when wlr-randr is not installed.
randr_json() {
    wlr-randr --json 2>/dev/null
}

# Current size of a monitor, from mango itself (no wlr-randr needed).
dims() {
    mmsg get monitor "$1" 2>/dev/null | python3 -c '
import json, sys
try:
    m = json.load(sys.stdin)
    print(m["width"], m["height"])
except Exception:
    print(1920, 1080)
'
}

# Show an error as a notification too: this script usually runs from a
# Waybar click, where nobody sees stderr.
fail() {
    echo "$1" >&2
    notify-send -a monitor-layout "Monitor" "$1" 2>/dev/null || true
    exit "${2:-1}"
}

# Detected monitors: built-in panel and first external output.
# Read from sysfs, not wlr-randr: a disabled output drops out of wlr-randr,
# and then it could never be found again to turn it back on.
names=""
for c in /sys/class/drm/card*-*; do
    [ -e "$c/status" ] || continue
    [ "$(cat "$c/status")" = connected ] || continue
    n=$(basename "$c")
    names="$names ${n#card*-}"
done

# Value of field $2 for output $1 in monitor.conf; 0 when not set.
flag() {
    d=$(edit_conf | grep -F "name:^$1\$" | tr ',' '\n' | sed -n "s/^$2://p")
    echo "${d:-0}"
}
is_disabled() { flag "$1" disable; }

# "width height rate" now in use on output $1, then "rate native|forced" for each
# rate to offer: those the monitor lists at this size, and the usual ones below
# its fastest. A forced rate in use shows up as a mode too, so $2 (custom flag)
# tells it apart.
rates() {
    randr_json | python3 -c '
import json, sys
name, custom = sys.argv[1], sys.argv[2] == "1"
for h in json.load(sys.stdin):
    if h["name"] != name:
        continue
    modes = h.get("modes", [])
    now = next(m for m in modes if m.get("current"))
    size = (now["width"], now["height"])
    native = {round(m["refresh"]) for m in modes
              if (m["width"], m["height"]) == size and not (custom and m is now)}
    print(*size, round(now["refresh"]))
    usual = {r for r in (120, 90, 75, 60) if native and r < max(native)}
    for r in sorted(native | usual, reverse=True):
        print(r, "native" if r in native else "forced")
' "$1" "$2" 2>/dev/null
}

main=""
ext=""
for n in $names; do
    case $n in
        eDP*|LVDS*|DSI*) [ -z "$main" ] && main=$n ;;
        *) [ -z "$ext" ] && ext=$n ;;
    esac
done
# A desktop has no built-in screen: its first two monitors take the two places.
if [ -z "$main" ]; then
    set -- $names
    main=${1:-}; ext=${2:-}
fi

label() {
    case $1 in
        eDP*|LVDS*|DSI*) echo "built-in ($1)" ;;
        *) echo "external ($1)" ;;
    esac
}

onoff() { [ "$(is_disabled "$1")" = 1 ] && echo "turn on" || echo "turn off"; }

# Set $target: the screen that is on, or ask when both are.
pick_target() {
    target=$main
    [ -n "$ext" ] || return 0
    [ "$(is_disabled "$ext")" = 1 ] && return 0
    if [ "$(is_disabled "$main")" = 1 ]; then target=$ext; return 0; fi
    target=$( { label "$ext"; label "$main"; } | pick "which screen")
    [ -n "$target" ] || exit 0
    target=${target##*\(}; target=${target%)}
}

# Turn output $1 off (1) or on (0).
set_disabled() {
    apply_conf "$(edit_conf "$1=disable:$2")"
    [ "$dry" -eq 0 ] || return 0
    [ "$2" = 1 ] && verb=disable_monitor || verb=enable_monitor
    mmsg dispatch "$verb,$1" >/dev/null
}

if [ -z "$action" ]; then
    action=$( {
        printf 'resolution\nrefresh rate\n'
        if [ -n "$ext" ]; then
            echo "layout"
            echo "$(onoff "$main") $(label "$main")"
            echo "$(onoff "$ext") $(label "$ext")"
        fi
    } | pick 'monitor')
    case $action in
        "") exit 0 ;;
        "refresh rate") action=refresh ;;
        turn*"($main)") action=toggle-main ;;
        turn*"($ext)") action=toggle-ext ;;
    esac
fi

case $action in
    layout)
        [ -n "$ext" ] || fail "No external monitor connected."
        if [ -z "$choice" ]; then
            choice=$(printf 'top\nleft\nright\nbottom\n' | pick "$ext")
            [ -n "$choice" ] || exit 0
        fi
        set -- $(dims "$main"); mw=$1; mh=$2
        set -- $(dims "$ext");  ew=$1; eh=$2
        # Positions must not be negative (XWayland bug), so the layout is built from 0,0.
        case $choice in
            top)    main_x=0;   main_y=$eh; ext_x=0;  ext_y=0 ;;
            left)   main_x=$ew; main_y=0;   ext_x=0;  ext_y=0 ;;
            right)  main_x=0;   main_y=0;   ext_x=$mw; ext_y=0 ;;
            bottom) main_x=0;   main_y=0;   ext_x=0;  ext_y=$mh ;;
            *) fail "Unknown layout: $choice (use top, left, right or bottom)" 2 ;;
        esac
        apply_conf "$(edit_conf "$main=x:$main_x,y:$main_y" "$ext=x:$ext_x,y:$ext_y")"
        echo "External monitor $ext placed $choice of $main."
        ;;

    refresh)
        pick_target
        was_custom=$(flag "$target" custom)
        list=$(rates "$target" "$was_custom") || list=""
        [ -n "$list" ] || fail "Cannot read the refresh rates of $target. Is it on, and wlr-randr installed?"
        set -- $(printf '%s\n' "$list" | head -n 1); w=$1; h=$2; old=$3
        list=$(printf '%s\n' "$list" | tail -n +2)
        if [ -z "$choice" ]; then
            choice=$(printf '%s\n' "$list" | sed "s/ native$/ Hz/; s/ forced$/ Hz (forced)/; s/^$old Hz.*/& */" | pick "$(label "$target")")
            [ -n "$choice" ] || exit 0
            choice=${choice%% *}
        fi
        kind=$(printf '%s\n' "$list" | sed -n "s/^$choice //p")
        [ -n "$kind" ] || fail "$target cannot do $choice Hz." 2
        custom=0; [ "$kind" = forced ] && custom=1
        apply_conf "$(edit_conf "$target=width:$w,height:$h,refresh:$choice,custom:$custom")"
        [ "$dry" -eq 0 ] || exit 0
        # The monitor does not list this rate and may stay black: without a
        # "keep" within 15 seconds, go back.
        if [ "$custom" = 1 ]; then
            sleep 2
            now=$(rates "$target" 1 | head -n 1) || now=""
            answer=""
            [ "$now" = "$w $h $choice" ] &&
                answer=$(printf 'keep\ngo back\n' | timeout 15 fuzzel --dmenu --prompt "$choice Hz, back in 15 s: " --minimal-lines || true)
            if [ "$answer" != keep ]; then
                apply_conf "$(edit_conf "$target=width:$w,height:$h,refresh:$old,custom:$was_custom")"
                [ "$answer" = "go back" ] || fail "$target stays at $old Hz: $choice Hz did not work or was not confirmed."
                exit 0
            fi
        fi
        echo "$target set to $choice Hz."
        ;;

    resolution)
        pick_target
        # "WxH rate" per size, with "*" for the one in use. The rate stays as it
        # is where the size allows it, else the next one below, else the lowest.
        sizes=$(randr_json | python3 -c '
import json, sys
for h in json.load(sys.stdin):
    if h["name"] != sys.argv[1]:
        continue
    modes = h.get("modes", [])
    now = next((m for m in modes if m.get("current")), modes[0])
    sizes = {}
    for m in modes:
        sizes.setdefault((m["width"], m["height"]), set()).add(round(m["refresh"]))
    for (w, hh), rates in sizes.items():
        rate = max((r for r in rates if r <= round(now["refresh"])), default=min(rates))
        mark = " *" if (w, hh) == (now["width"], now["height"]) else ""
        print(f"{w}x{hh} {rate}{mark}")
' "$target" 2>/dev/null) || sizes=""
        [ -n "$sizes" ] || fail "Cannot read the sizes of $target. Is it on, and wlr-randr installed?"
        if [ -z "$choice" ]; then
            choice=$(printf '%s\n' "$sizes" | sed 's/ [0-9]*//' | pick "$(label "$target")")
            [ -n "$choice" ] || exit 0
            choice=${choice% \*}
        fi
        rate=$(printf '%s\n' "$sizes" | sed -n "s/^$choice \([0-9]*\).*/\1/p")
        [ -n "$rate" ] || fail "$target cannot do $choice." 2
        # The size in use: nothing to do, and a forced rate stays.
        printf '%s\n' "$sizes" | grep -qx "$choice [0-9]* \*" && exit 0
        apply_conf "$(edit_conf "$target=width:${choice%x*},height:${choice#*x},refresh:$rate,custom:0")"
        echo "$target set to $choice at $rate Hz."
        # The screens touched at their old sizes: place them again.
        if [ "$dry" -eq 0 ] && [ -n "$ext" ] && [ "$(is_disabled "$main")$(is_disabled "$ext")" = 00 ]; then
            if [ "$(flag "$main" y)" != 0 ]; then side=top
            elif [ "$(flag "$main" x)" != 0 ]; then side=left
            elif [ "$(flag "$ext" x)" != 0 ]; then side=right
            elif [ "$(flag "$ext" y)" != 0 ]; then side=bottom
            else exit 0
            fi
            sleep 1
            sh "$0" layout "$side"
        fi
        ;;

    toggle-main|toggle-ext)
        [ -n "$ext" ] || fail "There is only one screen."
        target=$main
        [ "$action" = toggle-ext ] && target=$ext
        new_dis=$((1 - $(is_disabled "$target")))
        # Never leave every connected screen off: there would be no way back
        # except a TTY.
        if [ "$new_dis" = 1 ]; then
            others=0
            for n in $names; do
                [ "$n" != "$target" ] && [ "$(is_disabled "$n")" = 0 ] && others=1
            done
            [ "$others" = 1 ] || fail "Refusing to turn off $target: it is the only screen left on."
        fi
        set_disabled "$target" "$new_dis"
        ;;

    # One check of "watch": if every connected screen is off, turn on the first.
    rescue)
        [ -n "$main" ] || exit 0
        for n in $names; do
            [ "$(is_disabled "$n")" = 1 ] || exit 0
        done
        set_disabled "$main" 0
        ;;

    watch)
        sh "$0" rescue || true
        udevadm monitor --kernel --subsystem-match=drm | while read -r event; do
            case $event in KERNEL\[*) ;; *) continue ;; esac
            mmsg get version >/dev/null 2>&1 || exit 0  # this mango has ended
            sleep 1  # let the plug settle
            sh "$0" rescue || true
        done
        ;;

    *)
        echo "Usage: $0 [resolution|refresh|layout|toggle-main|toggle-ext|watch] [--dry-run]" >&2
        exit 2
        ;;
esac
