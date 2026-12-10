#!/bin/bash
# Snapshot this machine's Omaglass setup for install.sh: ./files mirrors $HOME, ./extra holds the rest.
# Re-run after every change you want to keep. Apple fonts: --with-fonts (≈310 MB, see README).
set -euo pipefail
HERE=$(dirname "$(readlink -f "$0")")
OUT=$HERE/files EXTRA=$HERE/extra
rm -rf "$OUT" "$EXTRA" && mkdir "$OUT" "$EXTRA"
cd ~  # globs below resolve in $HOME

# Every path in ./manifest (all layers); globs expand here in $HOME.
mapfile -t paths < <(sed -nE 's/^(ui|theme|apps(:[a-z]+)?|machine)[[:space:]]+//p' "$HERE/manifest" | while read -r p; do compgen -G "$p" || true; done)
[[ ${1:-} == --with-fonts ]] && paths+=(.local/share/fonts/apple)

# Aether's marker would let Aether regenerate (overwrite) the hand-tuned colors.
# Theme pictures are downloaded by wallpapers.sh, not stored.
tar cf - --exclude='.config/omarchy/themes/*/backgrounds/*' --exclude=.aether-managed --exclude='*.bak*' --exclude=__pycache__ "${paths[@]}" | tar xf - -C "$OUT"
# shell.json without the owner's dock pins and idle timings: those go to extra/shell-personal.json
# (install.sh puts them on only with the apps layer). Another user keeps their own.
SJ=$OUT/.config/omarchy/shell.json
jq '{dock: {pinned: .dock.pinned}, idle: .idle} | del(..|nulls)' "$SJ" > "$EXTRA/shell-personal.json"
jq 'del(.dock.pinned, .idle)' "$SJ" > "$SJ.tmp" && mv "$SJ.tmp" "$SJ"
# The theme hook rewrites the Qt icon theme on every light/dark switch: store the light one so the
# snapshot doesn't change with the time of day (install.sh applies a theme, which sets the right one).
QT=$OUT/.config/qtengine/config.json
jq '.theme.iconTheme = "MacTahoe-light"' "$QT" > "$QT.tmp" && mv "$QT.tmp" "$QT"
cp /usr/local/bin/slurp "$EXTRA/slurp"
# Weather widget location; auto-appearance needs it for sunrise/sunset.
cp ~/.local/state/omarchy/settings/weather.json "$EXTRA/weather.json" 2>/dev/null || true
git -C ~/.local/share/hyprglass/src rev-parse HEAD > "$EXTRA/hyprglass.rev"
# What this snapshot was made on: install.sh, check.sh and omaglass status compare against it.
{ echo "omarchy $(omarchy version)"; echo "hyprland $(hyprctl version -j | jq -r .tag)"; } > "$EXTRA/versions"
# Local fix on top of it: contour throttle on open (stale glass is fixed upstream since v1.2.0).
git -C ~/.local/share/hyprglass/src diff > "$EXTRA/hyprglass.patch"
# Rider window fixes (XWayland toolkit + OpenGL); hypr rules for its popups are in hyprland.lua.
grep -hE '^-D(awt\.toolkit\.name|sun\.java2d\.opengl)=' ~/.config/JetBrains/Rider*/rider64.vmoptions 2>/dev/null | sort -u > "$EXTRA/rider.vmoptions" || true
# Punto Switcher (install.sh builds it; --no-punto skips): source of the committed HEAD + personal config.
PUNTO_SRC=~/Work/ClaudeProjects/"Omarchy Punto Switcher"
if [[ -d $PUNTO_SRC/.git ]]; then
  mkdir -p "$EXTRA/punto/src"
  git -C "$PUNTO_SRC" archive HEAD | tar xf - -C "$EXTRA/punto/src"
  cp ~/.config/punto/config ~/.local/share/punto/exceptions "$EXTRA/punto/" 2>/dev/null || true
fi
# Omarchy Calculator (gnome-calculator fork behind F4): source of the committed HEAD, built by install.sh.
CALC_SRC=~/Work/ClaudeProjects/"Omarchy Calculator"
if [[ -d $CALC_SRC/.git ]]; then
  mkdir -p "$EXTRA/calculator/src"
  git -C "$CALC_SRC" archive HEAD | tar xf - -C "$EXTRA/calculator/src"
fi
du -sh "$OUT"

