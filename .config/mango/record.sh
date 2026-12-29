#!/bin/sh
# Record the screen: record.sh area | screen | sound (the screen with what is playing).
# Run it again, with anything, to stop. Saved in ~/Videos/Recordings.

set -eu

DIR="$HOME/Videos/Recordings"
note() { notify-send -a record "$@" 2>/dev/null || true; }
bar() { pkill -RTMIN+8 -x waybar || true; } # the red dot, see waybar/config.jsonc

if pkill -INT -x wf-recorder; then exit 0; fi
command -v wf-recorder >/dev/null || { note "Can't record" "wf-recorder is not installed"; exit 1; }

mkdir -p "$DIR"
file="$DIR/recording-$(date +%F-%H%M%S).mp4"
log="${XDG_RUNTIME_DIR:-/tmp}/wf-recorder.log"
# yuv420p plays everywhere, but needs even sizes; without the right colour range the video looks washed out
set -- "${1:-area}" -f "$file" -x yuv420p -p color_range=tv -F "crop=trunc(iw/2)*2:trunc(ih/2)*2"

mode=$1; shift
case $mode in
    area) geom=$(slurp) || exit 0; set -- "$@" -g "$geom" ;;
    *)  # with several screens: click the one to record
        if [ "$(wlr-randr | grep -c '^[^ ]')" -gt 1 ]; then
            out=$(slurp -o -r -f %o) || exit 0; set -- "$@" -o "$out"
        fi
        [ "$mode" != sound ] || set -- "$@" --audio=@DEFAULT_MONITOR@ ;;
esac

(sleep 0.5; bar) &
if wf-recorder "$@" >"$log" 2>&1 && [ -s "$file" ]; then note "Recording saved" "$file"; else note "Recording failed" "$(tail -n 2 "$log")"; fi
bar
