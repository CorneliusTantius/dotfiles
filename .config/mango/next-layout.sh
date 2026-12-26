#!/bin/sh
# Super+N and the bar's layout button: scroller -> tile -> floating -> scroller.
# mango has no floating layout, so "floating" means every window on the tag floats.
# shortcut: windows opened while floating are tiled, until mango has a floating layout.

set -eu

step=$( { mmsg get all-monitors; mmsg get all-clients; } | python3 -c '
import json, sys
dec, text = json.JSONDecoder(), sys.stdin.read().strip()
monitors, end = dec.raw_decode(text)
clients = json.loads(text[end:])["clients"]
mon = next(m for m in monitors["monitors"] if m["active"])
floating = [c["is_floating"] for c in clients
            if c["monitor"] == mon["name"] and c["is_visible"] and not c["is_minimized"]]
if floating and all(floating):
    print("to-scroller")
elif mon["layout_symbol"] == "T" and floating:
    print("to-floating")
else:
    print("next")
')

# mango floats every window in the same spot. If they still are, fan them out;
# windows you placed yourself keep their place.
fan_out() {
    { mmsg get all-monitors; mmsg get all-clients; } | python3 -c '
import json, sys
dec, text = json.JSONDecoder(), sys.stdin.read().strip()
monitors, end = dec.raw_decode(text)
mon = next(m for m in monitors["monitors"] if m["active"])
wins = [c for c in json.loads(text[end:])["clients"]
        if c["monitor"] == mon["name"] and c["is_visible"] and c["is_floating"] and not c["is_minimized"]]
if len({(c["x"], c["y"]) for c in wins}) < len(wins):
    step, per_fan = 40, 6
    w, h = int(mon["width"] * .6), int(mon["height"] * .65)
    spread = step * (min(len(wins), per_fan) - 1)
    x, y = mon["x"] + (mon["width"] - w - spread) // 2, mon["y"] + (mon["height"] - h - spread) // 2
    for i, c in enumerate(wins):
        # The second fan starts a little to the right of the first
        d, shift = step * (i % per_fan), step // 2 * (i // per_fan)
        print(c["id"], x + d + shift, y + d, w, h)
' | while read -r id x y w h; do
        mmsg dispatch "resizewin,$w,$h" "client,$id"
        mmsg dispatch "movewin,$x,$y" "client,$id"
    done
}

case $step in
    to-floating) mmsg dispatch toggle_all_floating; sleep 0.1; fan_out ;;
    to-scroller) mmsg dispatch toggle_all_floating; mmsg dispatch setlayout,scroller ;;
    next)        mmsg dispatch switch_layout ;;
esac >/dev/null
