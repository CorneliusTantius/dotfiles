#!/bin/sh
# Give the Limine boot menu the quiet look. Not part of install.sh: run it
# yourself; it asks for your password.
#
# Only the options above the first boot entry change (the ones listed below);
# the entries stay as they are, byte for byte. The menu as it was before the
# first run is kept as limine.conf.before-quiet, in the same folder.
#
# Usage: sh limine-theme-install.sh          theme the boot menu
#        sh limine-theme-install.sh undo     put the first look back
#        sh limine-theme-install.sh filter   stdin -> stdout, changes nothing
set -eu
picture=$(cd "$(dirname "$0")" && pwd)/limine/quiet.png

theme="wallpaper: boot():/limine-quiet.png
wallpaper_style: centered
backdrop: 1e1e1e
interface_branding:
interface_branding_colour: 9b9b9e
interface_help_hidden: yes
interface_help_colour: 626265
interface_help_colour_bright: cfcfd1
term_font_scale: 2x2
term_palette: 161617;e08f89;a5c4ae;d3c394;9b9b9e;b5b5b8;cfcfd1;cfcfd1
term_palette_bright: 626265;edaaa5;bed6c5;e3d6b0;cfcfd1;cfcfd1;eeeeef;ffffff
term_background: ff000000
term_foreground: 9b9b9e
term_background_bright: 262627
term_foreground_bright: eeeeef
term_margin: 120
term_margin_gradient: 0"

# Replace those options in the menu read from stdin.
# "undo" as $1: take them from the old menu in file $2 instead.
filter() {
    python3 -c '
import re, sys
def split(text):
    m = re.search(r"(?m)^[ \t]*/", text)
    if not m:
        sys.exit("limine.conf has no boot entries")
    return text[:m.start()], text[m.start():]
key = lambda line: line.partition(":")[0].strip().lower().replace("color", "colour")
read = lambda path: open(path, encoding="utf-8", errors="surrogateescape").read()
theme = sys.argv[1].splitlines()
keys = {key(l) for l in theme}
sys.stdin.reconfigure(encoding="utf-8", errors="surrogateescape", newline="")
sys.stdout.reconfigure(encoding="utf-8", errors="surrogateescape", newline="")
head, entries = split(sys.stdin.read())
if len(sys.argv) > 2:
    theme = [l for l in split(read(sys.argv[2]))[0].splitlines() if key(l) in keys]
kept = [l for l in head.splitlines() if key(l) not in keys]
while kept and not kept[-1].strip():
    kept.pop()
sys.stdout.write("\n".join(kept + theme) + "\n\n" + entries)
' "$theme" "$@"
}

[ "${1:-}" = filter ] && { filter; exit; }

esp=$(sed -n 's/^ESP_PATH="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/default/limine 2>/dev/null | tail -n 1)
esp=${esp:-/boot}
conf=$esp/limine.conf
if ! sudo test -f "$conf"; then
    echo "No $conf: leaving the boot menu alone."
    exit 0
fi
# With a checksum of the menu inside the bootloader, an edited menu does not start.
if grep -rqsiE '^[[:space:]]*ENABLE_ENROLL_LIMINE_CONFIG="?yes' /etc/default/limine /etc/limine-entry-tool.conf /etc/limine-entry-tool.d; then
    echo "The boot menu is protected by a checksum: leaving it alone."
    exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
sudo cat "$conf" > "$tmp/old"
if [ "${1:-}" = undo ]; then
    sudo cat "$conf.before-quiet" > "$tmp/first"
    filter "$tmp/first" < "$tmp/old" > "$tmp/new"
else
    filter < "$tmp/old" > "$tmp/new"
    sudo cmp -s "$picture" "$esp/limine-quiet.png" || sudo cp "$picture" "$esp/limine-quiet.png"
    sudo test -f "$conf.before-quiet" || sudo cp "$conf" "$conf.before-quiet"
fi
cmp -s "$tmp/old" "$tmp/new" && exit 0
# Written next to it and then renamed, so there is a whole menu at any moment.
sudo cp "$tmp/new" "$conf.new"
sudo sync "$conf.new"
sudo cmp -s "$tmp/new" "$conf.new" || { sudo rm -f "$conf.new"; echo "Could not write $conf.new" >&2; exit 1; }
sudo mv "$conf.new" "$conf"
sudo sync "$esp"
echo "Boot menu updated: $conf"
