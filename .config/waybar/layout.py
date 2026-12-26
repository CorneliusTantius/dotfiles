#!/usr/bin/env python3
"""Layout for the bar: SC (scrolling), TL (tiling) or FL (floating); the full name is on hover.

mango has no floating layout and still says "tile" there, so this looks at the windows
(same rule as mango/next-layout.sh). Waybar runs one copy per screen.
"""
import json
import os
import selectors
import subprocess

NAMES = {"S": "Scrolling", "T": "Tiling"}
SHORT = {"Scrolling": "SC", "Tiling": "TL", "Floating": "FL"}
SCREEN = os.environ.get("WAYBAR_OUTPUT_NAME")


def name(monitors, clients):
    mon = next((m for m in monitors if m["name"] == SCREEN), None) or next(m for m in monitors if m["active"])
    floating = [c["is_floating"] for c in clients
                if c["monitor"] == mon["name"] and c["is_visible"] and not c["is_minimized"]
                and not (c["appid"] or "").startswith("popup")]
    if floating and all(floating):
        return "Floating"
    return NAMES.get(mon["layout_symbol"], mon["layout_symbol"])


def main():
    sel = selectors.DefaultSelector()
    for kind in ("monitors", "clients"):
        stream = subprocess.Popen(["mmsg", "watch", f"all-{kind}"], stdout=subprocess.PIPE, text=True, bufsize=1)
        sel.register(stream.stdout, selectors.EVENT_READ, kind)
    state, shown = {}, None
    while True:
        for key, _ in sel.select():
            line = key.fileobj.readline()
            if not line:
                return
            if line.strip():
                state[key.data] = json.loads(line)[key.data]
        if len(state) < 2:
            continue
        text = name(state["monitors"], state["clients"])
        if text != shown:
            shown = text
            tip = f"{text}\nSuper+N  next layout"
            if text == "Scrolling":
                tip += "\nAlt+X  window width"
            print(json.dumps({"text": SHORT.get(text, text), "tooltip": tip}), flush=True)


main()
