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

case $step in
    to-floating) mmsg dispatch toggle_all_floating ;;
    to-scroller) mmsg dispatch toggle_all_floating; mmsg dispatch setlayout,scroller ;;
    next)        mmsg dispatch switch_layout ;;
esac >/dev/null
