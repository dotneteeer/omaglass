#!/bin/bash
# Snapshot this machine's look for install.sh: ./files mirrors $HOME, ./extra holds the rest.
# Re-run after every change you want to keep. Apple fonts: --with-fonts (≈310 MB, see README).
set -euo pipefail
HERE=$(dirname "$(readlink -f "$0")")
OUT=$HERE/files EXTRA=$HERE/extra
rm -rf "$OUT" "$EXTRA" && mkdir "$OUT" "$EXTRA"
cd ~  # globs below resolve in $HOME

paths=(
  .config/hypr/{hyprland,autostart,input,monitors,bindings,looknfeel,liquidglass}.lua
  .config/omarchy/shell.json
  .config/omarchy/plugins
  .config/omarchy/hooks/theme-set.d/{claude-desktop,glass-tokens,gtk-tokens,tahoe-look}.sh
  .config/omarchy/hooks/post-boot.d/weather-refresh.sh
  .config/omarchy/polish-bin
  .config/omarchy/sf-icons
  .config/omarchy/themes/firewatch
  .config/omarchy/themes/firewatch-night
  .config/fontconfig/conf.d
  .config/gtk-4.0/gtk.css
  .config/gtk-{3,4}.0/settings.ini
  .config/imv/config
  .config/systemd/user/session.slice.d/50-ui-priority.conf
  .config/systemd/user/telegram-autostart-fix.path
  .config/systemd/user/telegram-autostart-fix.service
  .config/systemd/user/auto-appearance.service
  .config/systemd/user/auto-appearance.timer
  .config/systemd/user/app-claude@autostart.service.d/wait-tray.conf
  .local/share/applications/org.telegram.desktop.desktop
  .local/share/dbus-1/services/org.telegram.desktop.service
  .local/share/applications/Gmail.desktop
  .local/share/icons/hicolor/256x256/apps/gmail.png
  .local/share/nautilus-python/extensions/{open_terminal,open_claude,open_vscode,print_file}.py
  .local/bin/{agent-bypass,omarchy-menu-space,omarchy-popover-dismiss,print-file}
  .icons/default/index.theme
  .local/share/fonts/omarchy-sf-icons.ttf
  .local/share/icons/claude-clean.png
  .local/share/icons/polish-tiles
  .local/share/icons/MacTahoe-*
  .local/share/omarchy-google-dark
)
[[ ${1:-} == --with-fonts ]] && paths+=(.local/share/fonts/apple)

# Aether's marker would let Aether regenerate (overwrite) the hand-tuned colors.
tar cf - --exclude=.aether-managed --exclude='*.bak*' --exclude=__pycache__ "${paths[@]}" | tar xf - -C "$OUT"
cp /usr/local/bin/slurp "$EXTRA/slurp"
# Weather widget location; auto-appearance needs it for sunrise/sunset.
cp ~/.local/state/omarchy/settings/weather.json "$EXTRA/weather.json" 2>/dev/null || true
git -C ~/.local/share/hyprglass/src rev-parse HEAD > "$EXTRA/hyprglass.rev"
# Local fixes on top of it (stale layer glass after a window closes, contour throttle on open).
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

