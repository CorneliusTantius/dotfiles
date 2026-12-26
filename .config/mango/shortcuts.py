#!/usr/bin/env python3
"""Searchable list of the keyboard shortcuts (Super+/), read from mango's config.

A line "#: words" above a bind says what it does. The binds without one are
described by the table below; an action missing there is shown as it is written.
Usage: python3 shortcuts.py [--print]
"""
import os
import re
import subprocess
import sys

CONF = os.path.expanduser("~/.config/mango/config.conf")

# {} is the first argument of the action
ACTIONS = {
    "quit": "log out",
    "killclient": "close window",
    "focusstack": "focus the next window",
    "focusdir": "focus window {}",
    "move_client": "move window {}",
    "toggleglobal": "show window on every workspace",
    "viewtoleft": "workspace to the left",
    "viewtoright": "workspace to the right",
    "togglefloating": "float window, or put it back",
    "togglemaximizescreen": "maximize window",
    "togglefullscreen": "full screen",
    "togglefakefullscreen": "full screen inside the window",
    "minimized": "minimize window",
    "restore_minimized": "bring minimized window back",
    "toggleoverlay": "keep window on top",
    "toggle_scratchpad": "show or hide the scratchpad",
    "set_proportion": "window at full width",
    "switch_proportion_preset": "next window width",
    "dwindle_toggle_split_direction": "split the other way",
    "focusmon": "focus the {} screen",
    "tagmon": "send window to the {} screen",
    "togglegaps": "gaps on or off",
    "moveresize": {"curmove": "move window", "curresize": "resize window"},
    "incgaps": {"1": "bigger gaps", "-1": "smaller gaps"},
    "movewin": {"+0,-50": "move floating window up", "+0,+50": "move floating window down",
                "-50,+0": "move floating window left", "+50,+0": "move floating window right"},
    "resizewin": {"+0,-50": "floating window shorter", "+0,+50": "floating window taller",
                  "-50,+0": "floating window narrower", "+50,+0": "floating window wider"},
}
KEYS = {"return": "Enter", "escape": "Esc", "space": "Space", "slash": "/", "backslash": "\\",
        "print": "Print", "btn_left": "drag", "btn_right": "right drag",
        "xf86monbrightnessup": "Brightness up", "xf86monbrightnessdown": "Brightness down",
        "xf86audioraisevolume": "Volume up", "xf86audiolowervolume": "Volume down",
        "xf86audiomute": "Mute", "xf86audiomicmute": "Mic mute"}


def describe(action, args):
    known = ACTIONS.get(action)
    if isinstance(known, dict):
        known = known.get(args)
    return known.format(args.split(",")[0]) if known else f"{action} {args}".strip()


def shortcuts(text):
    found, note = {}, None
    for line in text.splitlines():
        if line.startswith("#:"):
            note = line[2:].strip()
            continue
        m = re.match(r"(?:mouse)?bind\w*\s*=\s*([^,]*),([^,]*),([^,]*),?(.*)", line)
        if m:
            mods, key, action, args = (part.strip() for part in m.groups())
            names = [mod.capitalize() for mod in mods.split("+") if mod.lower() != "none"]
            names.append(KEYS.get(key.lower(), key.capitalize()))
            keys = found.setdefault(note or describe(action, args), [])
            if "+".join(names) not in keys:
                keys.append("+".join(names))
        note = None
    return [(what, " or ".join(keys)) for what, keys in found.items()]


if __name__ == "__main__":
    with open(CONF) as f:
        rows = shortcuts(f.read())
    wide = max(len(what) for what, _ in rows) + 3
    lines = "\n".join(what.ljust(wide) + keys for what, keys in rows)
    if "--print" in sys.argv:
        print(lines)
    else:
        subprocess.run(["fuzzel", "--dmenu", "--prompt", "shortcuts: ", "--font", "JetBrains Mono:size=10",
                        "--width", str(max(map(len, lines.splitlines())) + 2), "--lines", "16"],
                       input=lines, text=True, stdout=subprocess.DEVNULL)
