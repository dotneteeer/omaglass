#!/bin/bash
# Light themes: denser terminal glass. Glassy gives every theme alpha 0.65, which over a
# light background lets the dark half of the wallpaper grey the lower part of the window
# (coloured text there fell to 1.9-2.6:1). 0.88 keeps a hint of glass and 3-4.6:1.
# Dark themes keep Glassy's value. The matching blur and Files opacity live in
# ~/.config/hypr/hyprland.lua. Safe to run by hand: bash light-density.sh
THEME=~/.local/state/omarchy/current/theme
mode=$(sed -nE 's/^mode[[:space:]]*=[[:space:]]*"(.*)"/\1/p' "$THEME/colors.toml" 2>/dev/null)
[[ $mode == light ]] || exit 0
grep -q '^alpha=0.65$' "$THEME/foot.ini" 2>/dev/null || exit 0
sed -i 's/^alpha=0.65$/alpha=0.88/' "$THEME/foot.ini"
omarchy-theme-set-foot
