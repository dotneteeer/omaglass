#!/bin/bash
# Reference screenshots of the shell, to compare after an update: ./ref.sh [dir] (default ref/<omarchy version>).
# Switches to an empty workspace, opens each surface over IPC, shoots it, closes it. Both themes:
# run once per theme (files are prefixed with the theme name). Look at old/new side by side.
set -euo pipefail
HERE=$(dirname "$(readlink -f "$0")")
ver=$(omarchy version); ver=${ver%%-*}
OUT=${1:-$HERE/ref/$ver}
theme=$(cat ~/.local/state/omarchy/current/theme.name)
mkdir -p "$OUT"
ipc() { qs ipc -n -p "${OMARCHY_PATH:-/usr/share/omarchy}/shell" call "$@" >/dev/null 2>&1 || true; }
shot() { sleep "${2:-0.9}"; grim -t jpeg -q 88 "$OUT/$theme-$1.jpg"; echo "$OUT/$theme-$1.jpg"; }

# An empty workspace: no windows behind the surfaces, nothing of the user's on screen.
ws=$(hyprctl workspaces -j | jq '[.[].id] | max + 1')
back=$(hyprctl activeworkspace -j | jq .id)
hyprctl dispatch "hl.dsp.focus({workspace=\"$ws\"})" >/dev/null
trap 'hyprctl dispatch "hl.dsp.focus({workspace=\"$back\"})" >/dev/null' EXIT

shot desktop
omarchy menu summon root >/dev/null; shot menu; omarchy menu close >/dev/null
omarchy menu summon learn.keybindings >/dev/null; shot keybindings 1.2; omarchy menu close >/dev/null
ipc omarchy.dock apps; shot appgrid; ipc omarchy.dock apps; sleep 0.5
for p in omarchy.clock omarchy.audio omarchy.network omarchy.bluetooth; do
  ipc "$p" open; shot "${p#omarchy.}"; ipc "$p" close; sleep 0.4
done
omarchy-shell -q shell summon omarchy.osd '{"icon":"󰕾","message":"","value":"40","progressText":"40%","max":"100","duration":""}'; shot osd 0.5
notify-send -a firewatch-ref "Reference" "Notification toast"; shot toast 0.8
