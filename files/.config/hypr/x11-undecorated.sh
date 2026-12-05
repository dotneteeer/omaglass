#!/bin/bash
# Tags the XWayland windows of a PID that asked X11 for no decorations
# (_MOTIF_WM_HINTS decorations = 0: splash screens, frameless popups), so
# hyprland.lua can keep the floating titlebar off them. Called on window.open.
pid=$1
for id in $(xdotool search --pid "$pid" 2>/dev/null); do
  hints=$(xprop -id "$id" _MOTIF_WM_HINTS 2>/dev/null) || continue
  # flags, functions, decorations, ...: undecorated = decorations flag (0x2) set and value 0.
  awk -F'= ' '{ split($2, f, ", "); exit !(and(strtonum(f[1]), 2) && strtonum(f[3]) == 0) }' <<<"$hints" || continue
  name=$(xprop -id "$id" _NET_WM_NAME 2>/dev/null | sed -n 's/^[^=]*= "\(.*\)"$/\1/p')
  hyprctl clients -j | jq -r --argjson p "$pid" --arg t "$name" \
    '.[] | select(.xwayland and .pid == $p and .title == $t and (.tags | any(startswith("x11-undecorated")) | not)) | .address' |
    while read -r a; do
      hyprctl dispatch "hl.dsp.window.tag({ tag = \"+x11-undecorated\", window = \"address:$a\" })" >/dev/null
    done
done
