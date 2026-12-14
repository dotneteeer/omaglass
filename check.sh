#!/bin/bash
# Health check of the Omaglass setup, for after every Omarchy update (see UPDATE.md).
#
#   check.sh                    check this machine
#   check.sh --against <pkg>... pre-flight, before updating: what the new omarchy and
#                               omarchy-settings packages (.pkg.tar.zst, from `sudo pacman -Sw`) would break
# Exit status: number of failed checks (0 = all green).
set -uo pipefail
HERE=$(dirname "$(readlink -f "$0")")
fails=0
ok()   { printf '\033[32m ok \033[0m %s\n' "$*"; }
bad()  { printf '\033[31mFAIL\033[0m %s\n' "$*"; fails=$((fails + 1)); }
note() { printf '\033[33m -- \033[0m %s\n' "$*"; }
want() { local v; v=$(sed -n "s/^$1 //p" "$HERE/extra/versions" 2>/dev/null); echo "${v:-?}"; }

manifest_paths() { sed -nE "s/^(${1:-ui|theme|apps(:[a-z]+)?|machine})[[:space:]]+//p" "$HERE/manifest"; }

if [[ ${1:-} == --against ]]; then
  shift
  (($#)) || { echo "usage: check.sh --against <omarchy pkg> [<omarchy-settings pkg>]" >&2; exit 2; }
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  for pkg; do bsdtar -xf "$pkg" -C "$tmp" usr/share/omarchy || { echo "cannot unpack $pkg" >&2; exit 2; }; done
  new=$tmp/usr/share/omarchy
  echo "Pre-flight: ${*##*/} against Omaglass made on Omarchy $(want omarchy)"
  echo; echo "Shell clones:"
  "$HERE/clones.sh" status "$new/shell/plugins"
  echo; echo "New migrations that touch Omaglass paths:"
  cur=${OMAGLASS_CURRENT:-/usr/share/omarchy} done_dir=${OMAGLASS_DONE:-~/.local/state/omarchy/migrations}
  hit=0
  shopt -s nullglob
  for m in "$new"/migrations/*.sh; do
    [[ -e $done_dir/${m##*/} || -e $cur/migrations/${m##*/} ]] && continue
    while read -r p; do
      k=${p%%\**}; k=${k#.config/}
      grep -qF "$k" "$m" && { echo "  ${m##*/}: $p"; hit=1; }
    done < <(manifest_paths)
    grep -qE 'gsettings set|xdg-mime|button-layout|icon-theme' "$m" && { echo "  ${m##*/}: GNOME settings / default apps"; hit=1; }
    r=$(grep -ohE '(omarchy-pkg-drop|pacman -R[a-z]*( --noconfirm)?) [a-z0-9 ._-]+|for package_name in [a-z0-9 ._-]+' "$m" | sed -E 's/^(omarchy-pkg-drop|pacman -R[a-z]*( --noconfirm)?|for package_name in) //' | tr ' ' '\n' | grep -vE '^(--|$)' | sort -u | xargs)
    [[ -n $r ]] && { echo "  ${m##*/}: removes packages: $r"; hit=1; }
  done
  ((hit)) || echo "  none"
  echo; echo "Stock config templates changed (Omaglass replaces these):"
  for f in $(manifest_paths ui | grep '^\.config/'); do
    s=${f#.config/}
    [[ -f $new/config/$s ]] && ! cmp -s "$new/config/$s" "$cur/config/$s" && echo "  $s"
  done
  echo; echo "Hyprland in the new release needs hyprglass rebuilt if its version changes: check 'pacman -Si hyprland'."
  exit 0
fi

echo "Omarchy $(omarchy version) (Omaglass made on $(want omarchy)), $(hyprctl version -j | jq -r .tag) (hyprglass built for $(want hyprland))"
echo "mode: $(cat ~/.local/state/omaglass/mode 2>/dev/null || echo on)"
[[ $(cat ~/.local/state/omaglass/mode 2>/dev/null) == off ]] && { note "Omaglass is off: nothing to check"; exit 0; }

# Hyprland
errs=$(hyprctl configerrors)
[[ -z ${errs//[[:space:]]/} ]] && ok "Hyprland config loads" || bad "Hyprland config errors: $errs"
hyprctl plugin list | grep -q hyprglass && ok "hyprglass loaded" ||
  bad "hyprglass not loaded (rebuild: make -C ~/.local/share/hyprglass/src; load: hyprctl plugin load ~/.local/share/hyprglass/src/hyprglass.so)"
# A glass config that hangs Hyprland only shows at the next login, as a desktop that never comes
# (2026-12-14: reading hl.plugin.hyprglass before the plugin was loaded). Boot a nested Hyprland
# with liquidglass.lua alone and require it to answer.
boot_test() {
  local d; d=$(mktemp -d); local before; before=$(ls "$XDG_RUNTIME_DIR/hypr")
  printf 'hl.config({ misc = { disable_hyprland_logo = true } })\ndofile("%s")\n'  "${OMAGLASS_GLASS_LUA:-$HOME/.config/hypr/liquidglass.lua}" > "$d/cfg.lua"
  timeout -s KILL 15 Hyprland --config "$d/cfg.lua" >/dev/null 2>&1 & local pid=$!
  local up=1 sig
  for _ in $(seq 20); do
    sleep 0.5
    sig=$(comm -13 <(echo "$before") <(ls "$XDG_RUNTIME_DIR/hypr") | head -1)
    [[ -n $sig ]] && HYPRLAND_INSTANCE_SIGNATURE=$sig timeout 1 hyprctl plugin list 2>/dev/null | grep -q hyprglass && { up=0; break; }
  done
  kill -9 "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  [[ -n $sig ]] && rm -rf "${XDG_RUNTIME_DIR:?}/hypr/$sig"; rm -rf "$d"
  return $up
}
[[ -n ${WAYLAND_DISPLAY:-} ]] && { boot_test && ok "liquidglass.lua boots (nested Hyprland)" ||
  bad "liquidglass.lua hangs or fails a nested Hyprland: the next login would never reach the desktop"; }
binds=$(hyprctl binds -j)
# modmask: SHIFT 1, CTRL 4, ALT 8, SUPER 64
for b in "65 F File manager" "64 SPACE Omarchy menu" "64 K " "65 A Claude" "0 F4 Calculator" "0 F3 Gmail" "0 Pause Punto: convert last word"; do
  read -r m k d <<<"$b"
  jq -e --argjson m "$m" --arg k "$k" --arg d "$d" 'any(.[]; .modmask == $m and .key == $k and (.description | startswith($d)))' <<<"$binds" >/dev/null &&
    ok "bind $k (mods $m) ${d:-}" || bad "bind $k (mods $m) ${d:-} missing"
done

# Warnings stock 4.6 has too (the same code in omarchy.*): not ours to fix.
KNOWN_STOCK='claude-light\.svg|Binding loop detected for property "(layout|placements)"'
# Shell: no runtime QML errors from the clones (a broken clone logs 'falling back' to stock)
pid=$(pgrep -o -f "quickshell.*omarchy/shell")
if [[ -z $pid ]]; then bad "Omarchy shell not running"
else
  log=$(journalctl --user _PID="$pid" --no-pager -o cat | sed 's/\x1b\[[0-9;]*m//g')
  errs=$(grep -E 'WARN|ERROR' <<<"$log" | grep -v qmlscanner | grep -E 'user\.|falling back|is not a type|unavailable|RangeError' |
    grep -vE "$KNOWN_STOCK" | sort -u)
  [[ -z $errs ]] && ok "shell log clean (pid $pid)" || bad "shell warnings:"$'\n'"$(head -20 <<<"$errs")"
fi
"$HERE/clones.sh" status | grep -q "all clones match" && ok "clones match their stock base" ||
  bad "clones lag behind stock: run ./clones.sh status"

# Services and settings
for u in punto.service auto-appearance.timer download-notify.service claude-token-refresh.timer; do
  systemctl --user is-active -q "$u" && ok "$u" || bad "$u not active"
done
failed=$(systemctl --user --failed --no-legend --plain | awk '{print $1}')
[[ -z $failed ]] && ok "no failed user units" || bad "failed user units: $failed"
pgrep -f omarchy-popover-dismiss >/dev/null && ok "popover-dismiss running" || bad "popover-dismiss not running"
g() { gsettings get "$1" "$2" | tr -d "'"; }
iconset=$(omarchy-icons-current --id 2>/dev/null)
if [[ $iconset == original ]]; then
  [[ $(g org.gnome.desktop.interface icon-theme) == MacTahoe* ]] && ok "icons $(g org.gnome.desktop.interface icon-theme)" || bad "icon-theme is $(g org.gnome.desktop.interface icon-theme)"
else note "app icon set $iconset (MacTahoe only with 'original')"; fi
[[ $(g org.gnome.desktop.interface cursor-theme) == macOS ]] && ok "cursor macOS" || bad "cursor-theme is $(g org.gnome.desktop.interface cursor-theme)"
[[ $(g org.gnome.desktop.wm.preferences button-layout) == appmenu:close ]] && ok "GTK close button" || bad "button-layout is $(g org.gnome.desktop.wm.preferences button-layout)"
[[ $(g org.gnome.desktop.sound theme-name) == ocean ]] && ok "sounds ocean" || bad "sound theme is $(g org.gnome.desktop.sound theme-name)"

for m in inode/directory:org.gnome.Nautilus.desktop video/mp4:org.gnome.Showtime.desktop audio/mpeg:io.bassi.Amberol.desktop image/jpeg:org.gnome.Loupe.desktop application/pdf:org.gnome.Papers.desktop text/plain:org.gnome.TextEditor.desktop; do
  [[ $(xdg-mime query default "${m%%:*}") == "${m#*:}" ]] && ok "${m%%:*} → ${m#*:}" || bad "${m%%:*} opens with $(xdg-mime query default "${m%%:*}")"
done

# Files: what the update (or anything else) changed since the last collect.sh
changed=$(cd ~ && manifest_paths | while read -r p; do compgen -G "$p"; done | while read -r p; do
  case $p in  # collect.sh normalises these two: compare without the personal/time-of-day keys
    .config/omarchy/shell.json) cmp -s <(jq -S 'del(.dock.pinned, .idle)' ~/"$p") <(jq -S . "$HERE/files/$p") || echo "$p"; continue ;;
    .config/qtengine/config.json) cmp -s <(jq -S 'del(.theme.iconTheme)' ~/"$p") <(jq -S 'del(.theme.iconTheme)' "$HERE/files/$p") || echo "$p"; continue ;;
  esac
  diff -rq --no-dereference --exclude=.aether-managed --exclude='*.bak*' --exclude=__pycache__ ~/"$p" "$HERE/files/$p" >/dev/null 2>&1 || echo "$p"; done)
[[ -z $changed ]] && ok "live files match the repo" || note "differ from the repo (update overwrote them, or not collected yet):"$'\n'"$(sed 's/^/      /' <<<"$changed")"

echo; ((fails)) && echo "$fails check(s) failed" || echo "all green"
exit "$fails"
