#!/bin/bash
# Turn a stock Omarchy 4 into Omaglass, in layers (see ./manifest):
#   ui       the macOS-inspired look and behaviour (glass rim, Liquid Glass shell, springs, SF fonts,
#            MacTahoe icons, macOS cursor, Ocean sounds, cloned shell widgets, screenshot thumbnail,
#            Spotlight-style file search, auto light/dark at sunrise/sunset)
#   theme    Omaglass / Omaglass Night; wallpapers downloaded by wallpapers.sh
#   apps     app groups anyone can pick (--apps): files, viewers, calculator, punto, chrome, vscode,
#            clipboard; plus the owner's own apps and fixes (Gmail PWA, Claude, JetBrains…, --owner)
#   machine  monitor, input, UI memory protection, A4 paper, weather location
#
# Usage: ./install.sh [--theme NAME|none] [--apps[=LIST]] [--owner] [--extra-wallpapers] [--no-root] [--no-glass] [--no-punto]
#   (no layer flags)    Omaglass and the themes: what anyone installs
#   --apps              also pick app groups from a list (see README, "Apps")
#   --apps=files,viewers   the same without asking; groups: files viewers calculator punto chrome vscode clipboard
#   --owner             everything of the owner's: all app groups, their own apps, the machine layer (monitor, input…)
#   --theme NAME        theme to apply (default omaglass; none = keep the current one)
#   --no-apps, --no-machine   accepted for old instructions; they are the default now
#   --extra-wallpapers  also the extra wallpaper families (≈25 more)
#   --no-root   skip sudo steps (slurp wrapper; with apps/machine: Chrome policy dir, memory protection, A4)
#   --no-glass  don't build the hyprglass plugin (shell keeps plain blur)
#   --no-punto  skip Punto Switcher (its install needs sudo once: uinput rule + input group)
# Safe to re-run. Everything it overwrites is saved to ~/.local/state/omaglass/backup-*.tgz first.
# Afterwards `omaglass off` / `omaglass on` switch between stock Omarchy and Omaglass (see README).
set -euo pipefail
ARGS=("$@")

HERE=$(dirname "$(readlink -f "$0")")
SRC=$HERE/files  # mirrors $HOME
EXTRA=$HERE/extra
THEME=omaglass THEME_SET=0 ROOT=1 GLASS=1 PUNTO=1 OWNER=0 MACHINE=0 PICK=0 GIVEN=0 APPS= EXTRA_WP=
ALL_GROUPS="files viewers calculator punto chrome vscode clipboard"
while (($#)); do
  case $1 in
    --theme) THEME=$2 THEME_SET=1; shift ;;
    --owner) OWNER=1 MACHINE=1 APPS=$ALL_GROUPS ;;
    --apps) PICK=1 GIVEN=1 ;;
    --apps=*) GIVEN=1 APPS=${1#--apps=}; APPS=${APPS//,/ } ;;
    --no-apps|--no-machine) ;;
    --extra-wallpapers) EXTRA_WP=--extra ;;
    --no-root) ROOT=0 ;;
    --no-glass) GLASS=0 ;;
    --no-punto) PUNTO=0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!! %s\033[0m\n' "$*" >&2; }

# ---------------------------------------------------------------- checks
[[ $EUID -ne 0 ]] || { echo "Run as your user, not root." >&2; exit 1; }
[[ -d $SRC/.config/hypr ]] || { echo "No $SRC — run collect.sh on the source machine first." >&2; exit 1; }
command -v omarchy >/dev/null || { echo "Omarchy not found." >&2; exit 1; }
ver=$(omarchy version 2>/dev/null || echo 0)
[[ ${ver%%.*} -ge 4 ]] || { echo "Needs Omarchy 4.x (Lua Hyprland config); found $ver." >&2; exit 1; }
made=$(sed -n 's/^omarchy //p' "$EXTRA/versions" 2>/dev/null)
[[ ${ver%%-*} == "${made%%-*}" ]] || warn "Made on Omarchy $made, this is $ver: shell clones may need ./clones.sh merge (see UPDATE.md)."
[[ $THEME == none || -d $SRC/.config/omarchy/themes/$THEME || -d ~/.config/omarchy/themes/$THEME || -d ${OMARCHY_PATH:-/usr/share/omarchy}/themes/$THEME ]] ||
  { echo "Unknown theme: $THEME" >&2; exit 1; }
# App groups: a list to tick (--apps), checked names, and the result saved for `omaglass update`.
if ((PICK && !OWNER)); then
  [[ -t 0 ]] || { echo "--apps asks which groups to install: run it in a terminal or name them, --apps=files,viewers" >&2; exit 2; }
  picked=$(gum choose --no-limit --height 12 --header "App groups to install (x ticks, Enter installs; README, \"Apps\")" \
    "files       Nautilus as the file manager, preview on Space, Open in Terminal, Print" \
    "viewers     Loupe, Papers, Text Editor, Showtime, Amberol, File Roller as default apps" \
    "calculator  Omarchy Calculator on F4 (built from source, a minute or two)" \
    "punto       Punto Switcher: fix text typed in the wrong layout (EN/RU), Pause" \
    "chrome      Google Chrome as the browser" \
    "vscode      VS Code for code files" \
    "clipboard   Super+C / V / X / A copy, paste, cut, select all in every app") || exit 1
  APPS=$(awk '{print $1}' <<<"$picked" | xargs)
fi
# A re-run without --apps keeps the groups picked last time.
((OWNER || GIVEN)) || APPS=$(cat ~/.local/state/omaglass/app-groups 2>/dev/null || true)
for g in $APPS; do [[ " $ALL_GROUPS " == *" $g "* ]] || { echo "Unknown app group: $g (groups: $ALL_GROUPS)" >&2; exit 2; }; done
has() { [[ " $APPS " == *" $1 "* ]]; }
for i in "${!ARGS[@]}"; do [[ ${ARGS[i]} == --apps* ]] && unset 'ARGS[i]'; done
((OWNER)) || [[ -z $APPS ]] || ARGS+=("--apps=${APPS// /,}")
ARGS=("${ARGS[@]}")
has punto || PUNTO=0

# The layers to install, as paths in files/ (globs from ./manifest).
layers=ui\|theme; ((OWNER)) && layers+=\|apps; ((MACHINE)) && layers+=\|machine
for g in $APPS; do layers+="|apps:$g"; done
mapfile -t paths < <(cd "$SRC" && sed -nE "s/^($layers)[[:space:]]+//p" "$HERE/manifest" | while read -r p; do compgen -G "$p" || true; done)

# ---------------------------------------------------------------- backup
step "Backing up files that will be replaced"
B=~/.local/state/omaglass
mkdir -p "$B"
mapfile -t existing < <(cd "$SRC" && find "${paths[@]}" -type f -o -type l | while read -r f; do [[ -e ~/$f || -L ~/$f ]] && echo "$f"; done)
existing+=(.config/omarchy/shell.toml .config/gtk-3.0/gtk.css .config/gtk-4.0/omarchy-tokens.css .config/mimeapps.list .config/uwsm/env)
(cd ~ && tar czf "$B/backup-$(date +%Y%m%d-%H%M%S).tgz" --ignore-failed-read "${existing[@]}" 2>/dev/null) || true
gsettings list-recursively org.gnome.desktop.interface > "$B/gsettings-$(date +%Y%m%d-%H%M%S).txt" || true
echo "saved to $B"

# ---------------------------------------------------------------- packages
step "Packages"
# poppler: PDF previews in the menu (polish-bin/menu-preview)
# swayidle: closes the screensaver on any input (polish-bin/screensaver-wake)
# inotify-tools: "Downloaded" notifications; imagemagick, libheif: wallpapers.sh; 7zip: SF fonts from Apple's dmg
omarchy-pkg-add adw-gtk-theme ocean-sound-theme 7zip poppler python swayidle inotify-tools imagemagick libheif
# MacTahoe icons (themes' icons.theme), macOS cursor
omarchy-pkg-aur-add mactahoe-icon-theme-git apple_cursor
# App groups (default apps are set under "Default apps").
# files: Nautilus + sushi (Space preview) instead of 4.6's Folio; GTK file chooser with the fast-preview shim.
if has files; then
  omarchy-pkg-drop folio 2>/dev/null || true
  omarchy-pkg-add nautilus nautilus-python sushi python-gobject poppler-glib
fi
# viewers: Loupe images, Papers PDF + print preview (gtk settings.ini), Text Editor, File Roller, Showtime video,
# Amberol music; Omaview goes (`omaview` becomes a shim to the default app).
if has viewers; then
  omarchy-pkg-drop omaview 2>/dev/null || true
  omarchy-pkg-add loupe papers gnome-text-editor file-roller showtime amberol
fi
# calculator: build deps, toolchain + libs (extra/calculator/src/install.sh checks the rest)
has calculator && omarchy-pkg-add base-devel meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libsoup3 mpfr libmpc
has chrome && omarchy-pkg-aur-add google-chrome
has vscode && omarchy-pkg-aur-add visual-studio-code-bin

# ---------------------------------------------------------------- files
step "Config files"
# Whole directories that are ours alone: replace, so stale files from older copies don't linger.
for d in $(cd "$SRC" && ls -d .config/omarchy/plugins/user.*) \
         $(cd "$SRC" && ls -d .config/omarchy/themes/*) \
         .config/omarchy/polish-bin .local/share/icons/polish-tiles .local/share/icons/polish-variants; do
  rm -rf "${HOME:?}/$d"
done
# Your own dock pins and idle timings survive the new shell.json (the owner's come with --owner).
# A re-run over Omaglass also keeps your bar (widgets added or removed, clock format): only a first
# install brings ours.
SJ=~/.config/omarchy/shell.json
mine='{dock: {pinned: .dock.pinned}, idle: .idle}'
rerun=0; [[ $(cat ~/.local/state/omaglass/mode 2>/dev/null) == on ]] && rerun=1 && mine='{dock: {pinned: .dock.pinned}, idle: .idle, bar: .bar}'
keep=$(jq -c "$mine | del(..|nulls)" "$SJ" 2>/dev/null || echo '{}')
(cd "$SRC" && tar cf - "${paths[@]}") | (cd ~ && tar xf - --no-same-owner)
((OWNER)) && [[ -s $EXTRA/shell-personal.json ]] && keep=$(cat "$EXTRA/shell-personal.json")
jq --argjson k "$keep" '. * $k' "$SJ" > "$SJ.tmp" && mv "$SJ.tmp" "$SJ"
# The menu bar clock in 12 hours where the locale has it (en_US: 10:07 AM), as macOS does.
if ((!rerun)) && [[ $(locale t_fmt 2>/dev/null) =~ %[rIlp] ]]; then
  jq '(.bar.layout[][] | select(.id == "omarchy.clock") | .format) = "ddd d MMM h:mm AP"' "$SJ" > "$SJ.tmp" && mv "$SJ.tmp" "$SJ"
fi
# Now Playing came after the first releases: a kept bar gets it once (`omaglass now-playing off`
# keeps it away for good).
if ((rerun)) && [[ ! -e ~/.local/state/omaglass/media-added ]]; then
  "$HERE/omaglass" now-playing on >/dev/null
fi
mkdir -p ~/.local/state/omaglass && touch ~/.local/state/omaglass/media-added
chmod +x ~/.config/omarchy/polish-bin/* ~/.config/omarchy/hooks/*/*.sh ~/.local/bin/omarchy-popover-dismiss
# Without --owner, hyprland.lua's require of apps.lua finds nothing: give it a file of the user's own that
# loads the app groups (~/.config/hypr/apps/*.lua); an older one gets the loader added once.
[[ -f ~/.config/hypr/apps.lua ]] || echo "-- Your apps' window rules and keybindings go here." > ~/.config/hypr/apps.lua
grep -qF 'require("hypr.apps." .. g)' ~/.config/hypr/apps.lua || cat >> ~/.config/hypr/apps.lua <<'LUA'

-- Omaglass app groups chosen at install (`./install.sh --apps`), one file each in ~/.config/hypr/apps/.
for _, g in ipairs({ "files", "viewers", "calculator", "punto", "chrome", "clipboard" }) do
  local f = io.open(os.getenv("HOME") .. "/.config/hypr/apps/" .. g .. ".lua")
  if f then f:close(); require("hypr.apps." .. g) end
end
LUA
# Groups not picked this time: their keybindings go (their apps and packages stay).
for g in $ALL_GROUPS; do has "$g" || rm -f ~/.config/hypr/apps/"$g".lua; done
# `omaglass off|on|status` on PATH; this install is the "on" state.
ln -sfn "$HERE/omaglass" ~/.local/bin/omaglass
mkdir -p ~/.local/state/omaglass && echo on > ~/.local/state/omaglass/mode
# For `omaglass update` (same options again) and the version warning after Omarchy updates.
flags=; ((${#ARGS[@]})) && flags=$(printf '%q ' "${ARGS[@]}")
echo "$flags" > ~/.local/state/omaglass/install-flags
echo "$made" > ~/.local/state/omaglass/made-for
echo "$APPS" > ~/.local/state/omaglass/app-groups

((OWNER)) && chmod +x ~/.local/bin/agent-bypass
has viewers && chmod +x ~/.local/bin/omaview
[[ -d ~/.local/share/nautilus-python/extensions ]] && chmod +x ~/.local/share/nautilus-python/extensions/*.py
if has files; then
  chmod +x ~/.local/bin/print-file
  # File chooser previews from the thumbnail cache, Space -> sushi (portal-gtk LD_PRELOAD drop-in).
  FP=~/.local/lib/portal-fastpreview
  gcc -shared -fPIC -O2 -o "$FP/fastpreview.so" "$FP/fastpreview.c" $(pkg-config --cflags --libs gtk+-3.0) -ldl ||
    { warn "fast-preview shim did not build: file chooser keeps stock previews"; rm -f ~/.config/systemd/user/xdg-desktop-portal-gtk.service.d/fastpreview.conf; }
fi

# ---------------------------------------------------------------- wallpapers
step "Wallpapers"
"$HERE/wallpapers.sh" $EXTRA_WP || warn "some wallpapers did not download: re-run $HERE/wallpapers.sh"

# ---------------------------------------------------------------- fonts
step "SF fonts"
FONTS=~/.local/share/fonts/apple
if [[ ! -f $FONTS/SF-Pro.ttf || ! -f $FONTS/SF-Mono-Regular.otf ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  mkdir -p "$FONTS"
  for name in SF-Pro SF-Mono; do
    echo "downloading $name from Apple…"
    curl -fL --progress-bar -o "$tmp/$name.dmg" "https://devimages-cdn.apple.com/design/resources/download/$name.dmg"
    # dmg -> pkg -> Payload -> cpio -> Library/Fonts
    7z x -y -o"$tmp/$name" "$tmp/$name.dmg" >/dev/null
    pkg=$(find "$tmp/$name" -name '*.pkg' -type f | head -1)
    7z x -y -o"$tmp/$name.pkg" "$pkg" >/dev/null
    7z x -y -o"$tmp/$name.payload" "$(find "$tmp/$name.pkg" -name Payload -type f | head -1)" >/dev/null
    7z x -y -o"$tmp/$name.fonts" "$(find "$tmp/$name.payload" -type f | head -1)" >/dev/null
    find "$tmp/$name.fonts" \( -name '*.otf' -o -name '*.ttf' \) -exec cp {} "$FONTS/" \;
  done
fi
fc-cache -f >/dev/null

# ---------------------------------------------------------------- icons
# Tahoe tiles for apps MacTahoe lacks, linked into every MacTahoe accent variant
# (omaglass-icon-tiles.path redraws them when apps are installed).
step "App icons"
~/.config/omarchy/polish-bin/icon-tiles || warn "icon tiles failed: apps without a MacTahoe icon keep their own"

# ---------------------------------------------------------------- Liquid Glass plugin
if ((GLASS)); then
  step "hyprglass plugin (Liquid Glass)"
  HG=~/.local/share/hyprglass/src
  rev=$(cat "$EXTRA/hyprglass.rev" 2>/dev/null || echo main)
  [[ -d $HG/.git ]] || git clone https://github.com/hyprnux/hyprglass "$HG"
  git -C "$HG" fetch -q origin
  # The pinned commit builds against the Hyprland in extra/versions; for another Hyprland try the
  # newest release tag. -f drops a previous run's patch so it re-applies cleanly.
  git -C "$HG" fetch -q --tags origin
  if [[ $(hyprctl version -j 2>/dev/null | jq -r .tag) == "$(sed -n 's/^hyprland //p' "$EXTRA/versions")" ]]; then
    git -C "$HG" checkout -q -f "$rev"
  else git -C "$HG" checkout -q -f "$(git -C "$HG" describe --tags --abbrev=0 origin/main)"; fi
  if [[ -s $EXTRA/hyprglass.patch ]] && ! git -C "$HG" apply "$EXTRA/hyprglass.patch"; then
    warn "hyprglass fixes (extra/hyprglass.patch) don't apply to this revision: building without them"
  fi
  if make -C "$HG" -j"$(nproc)" >/dev/null; then
    echo "built $HG/hyprglass.so"
  else
    warn "hyprglass build failed: the shell keeps plain blur (rebuild later with: make -C $HG)"
    rm -f "$HG/hyprglass.so"
  fi
fi

# ---------------------------------------------------------------- root bits
if ((ROOT)); then
  step "System files (sudo)"
  # Screenshot selection: blue fill, no square outline (wraps /usr/bin/slurp).
  sudo install -Dm755 "$EXTRA/slurp" /usr/local/bin/slurp
  # macOS tooltips in Omarchy's stock panels (patched over the stock files; a pacman hook re-applies).
  sudo "$HERE/stock-ui/install-root.sh"
  # Chrome follows the theme color (omarchy-theme-set-browser writes color.json here).
  has chrome && sudo install -d -m755 /etc/opt/chrome/policies/managed
  if ((MACHINE)); then
    # Keep Hyprland/quickshell in RAM under memory pressure: memory.low must be set on every parent.
    for u in user.slice "user-$UID.slice" "user@$UID.service"; do sudo systemctl set-property "$u" MemoryLow=4G; done
    # A4 paper: en_GB locale for LC_PAPER/LC_MEASUREMENT (uwsm env below) + libpaper default.
    if ! locale -a | grep -ix en_GB.utf8 >/dev/null; then
      sudo sed -i 's/^#\s*en_GB.UTF-8 UTF-8/en_GB.UTF-8 UTF-8/' /etc/locale.gen && sudo locale-gen >/dev/null
    fi
    echo a4 | sudo tee /etc/papersize >/dev/null
  fi
fi

# ---------------------------------------------------------------- Omarchy Calculator
has calculator && step "Omarchy Calculator"
if ! has calculator; then :
elif [[ -x $EXTRA/calculator/src/install.sh ]]; then
  # Build in a scratch copy so the bundle stays clean; installs to ~/.local (no sudo).
  build=$(mktemp -d)
  cp -r "$EXTRA/calculator/src/." "$build"
  # The calculator is in place before its last step, the icon cache, which GTK refuses for any non-ASCII
  # icon name in ~/.local/share/icons/hicolor (a web app named in Cyrillic): not worth stopping the install.
  (cd "$build" && ./install.sh) || warn "Calculator installed, but its icon cache step failed (non-ASCII icon name in ~/.local/share/icons/hicolor?)"
  rm -rf "$build"
else
  warn "No calculator source in $EXTRA/calculator (collect.sh copies it from ~/Work/ClaudeProjects); F4 will do nothing"
fi

# ---------------------------------------------------------------- Rider
# XWayland toolkit (native Wayland broke dialogs/focus on Hyprland) and the OpenGL pipeline
# (smooth at high refresh rates). Rider's popup rules live in hyprland.lua.
if ((OWNER)) && [[ -s $EXTRA/rider.vmoptions ]]; then
  step "Rider vmoptions"
  shopt -s nullglob
  dirs=(~/.config/JetBrains/Rider*/)
  shopt -u nullglob
  # Not started yet: Toolbox keeps an existing file and adds its own lines to it.
  ((${#dirs[@]})) || dirs=(~/.config/JetBrains/Rider2026.2/)
  for d in "${dirs[@]}"; do
    mkdir -p "$d"
    vm=$d/rider64.vmoptions
    touch "$vm"
    while read -r opt; do
      sed -i "/^${opt%%=*}=/d" "$vm"
      echo "$opt" >> "$vm"
    done < "$EXTRA/rider.vmoptions"
    echo "$vm"
  done
fi

# ---------------------------------------------------------------- Punto Switcher
if ((PUNTO)); then
  step "Punto Switcher"
  if [[ -x $EXTRA/punto/src/install.sh ]]; then
    omarchy-pkg-add wl-clipboard
    # Build in a scratch copy so the bundle stays clean.
    build=$(mktemp -d)
    cp -r "$EXTRA/punto/src/." "$build"
    # Its installer appends the keys to bindings.lua; they live in hypr/apps/punto.lua (twice = Pause undoes itself).
    cp ~/.config/hypr/bindings.lua "$build/bindings.lua.keep"
    (cd "$build" && ./install.sh)
    cp "$build/bindings.lua.keep" ~/.config/hypr/bindings.lua
    rm -rf "$build"
    mkdir -p ~/.config/punto ~/.local/share/punto
    [[ -f $EXTRA/punto/config ]] && cp "$EXTRA/punto/config" ~/.config/punto/config
    [[ -f $EXTRA/punto/exceptions ]] && cp "$EXTRA/punto/exceptions" ~/.local/share/punto/exceptions
    # It needs both layouts; without them the service would fail and restart every few seconds.
    layouts=$(hyprctl getoption input:kb_layout -j 2>/dev/null | jq -r .str)
    if [[ ,$layouts, == *,us,* && ,$layouts, == *,ru,* ]]; then
      systemctl --user restart punto.service 2>/dev/null || true
    else
      systemctl --user disable --now punto.service 2>/dev/null || true
      warn "Punto needs the us and ru keyboard layouts (you have: $layouts). Add ru, then: systemctl --user enable --now punto"
    fi
  else
    warn "No Punto source in $EXTRA/punto (collect.sh copies it from ~/Work/ClaudeProjects)"
  fi
fi

# ---------------------------------------------------------------- user services, apps
step "User services and app settings"
[[ -n $APPS ]] && { update-desktop-database ~/.local/share/applications 2>/dev/null || true; }
systemctl --user daemon-reload
# Appearance: Auto — light/dark theme pair at sunrise/sunset (location from the weather widget).
systemctl --user enable --now auto-appearance.timer >/dev/null 2>&1 || true
# "Downloaded" notifications (web-app windows have no toolbar for Chrome's own popup).
systemctl --user enable --now download-notify.service >/dev/null 2>&1 || true
systemctl --user enable --now omaglass-icon-tiles.path >/dev/null 2>&1 || true
# A notification when an Omarchy update moves past the version this Omaglass was made for.
systemctl --user enable --now omaglass-version-check.path >/dev/null 2>&1 || true
systemctl --user enable omaglass-version-check.service >/dev/null 2>&1 || true
# Agents widget limits: keep the Claude Code OAuth token fresh (only the CLI can refresh it). Apps layer.
((OWNER)) && { systemctl --user enable --now claude-token-refresh.timer >/dev/null 2>&1 || true; }

# Weather location (also drives auto-appearance; without one it asks geo.omarchy.org); keep one the widget already has.
W=~/.local/state/omarchy/settings/weather.json
((MACHINE)) && [[ ! -f $W && -f $EXTRA/weather.json ]] && install -Dm644 "$EXTRA/weather.json" "$W"

# ---------------------------------------------------------------- default apps
[[ -n $APPS ]] && step "Default apps"
mimes_of() { sed -n 's/^MimeType=//p' "/usr/share/applications/$1" | tr ';' ' '; }
if has viewers; then
# Loupe opens every image type (hyprland.lua keeps it opaque).
xdg-mime default org.gnome.Loupe.desktop $(mimes_of org.gnome.Loupe.desktop) image/heif image/jpg image/pjpeg image/x-png image/x-bmp image/pbm image/x-targa
xdg-mime default org.gnome.Papers.desktop application/pdf
xdg-mime default org.gnome.TextEditor.desktop text/plain text/markdown text/x-log
xdg-mime default org.gnome.FileRoller.desktop $(mimes_of org.gnome.FileRoller.desktop)
# GNOME players next to Loupe: Showtime for every video type, Amberol for every audio file and m3u
# playlists (also the aliases only mpv lists; pls excluded). Decibels, Celluloid and cliamp were dropped 2026-12-07.
media() { { mimes_of "$1"; mimes_of mpv.desktop 2>/dev/null; } | tr ' ' '\n' | grep "^$2/" | grep -v scpls | sort -u; }
xdg-mime default org.gnome.Showtime.desktop $(media org.gnome.Showtime.desktop video)
xdg-mime default io.bassi.Amberol.desktop $(media io.bassi.Amberol.desktop audio)
fi
if has vscode; then
# VS Code: code and unknown files (plain text, markdown, logs stay in Text Editor).
xdg-mime default com.microsoft.VSCode.desktop application/yaml application/x-yaml text/x-shellscript application/x-shellscript text/x-csrc \
  application/json text/x-python text/x-python3 application/javascript text/javascript application/x-typescript \
  text/css application/toml application/xml text/xml text/x-c++src text/x-c++hdr text/x-chdr \
  text/x-java text/x-go text/x-rust text/x-lua application/x-php application/sql application/octet-stream
# The owner reads markdown and logs in VS Code too (only .txt in Text Editor).
((OWNER)) && xdg-mime default com.microsoft.VSCode.desktop text/markdown text/x-log
fi
has files && xdg-mime default org.gnome.Nautilus.desktop inode/directory application/x-gnome-saved-search
if has chrome; then
# Chrome is the browser; links still go through omarchy-browser.desktop (hyprland-mimeapps.list) to focus it.
xdg-settings set default-web-browser google-chrome.desktop 2>/dev/null || true
xdg-mime default google-chrome.desktop text/html application/xhtml+xml x-scheme-handler/about x-scheme-handler/unknown x-scheme-handler/mailto
fi

# A4 and millimetres in print dialogs (read by uwsm at login; LANG stays as is).
((MACHINE)) && locale -a | grep -ix en_GB.utf8 >/dev/null && for v in LC_PAPER LC_MEASUREMENT; do
  grep -qs "^export $v=" ~/.config/uwsm/env || { mkdir -p ~/.config/uwsm; echo "export $v=en_GB.UTF-8" >> ~/.config/uwsm/env; }
done

# Windows opaque as on macOS (glass stays on the shell: bar, dock, menus).
omarchy hyprland window transparency opaque >/dev/null 2>&1 || true

# GNOME settings the theme hooks don't set themselves.
iface=org.gnome.desktop.interface
gsettings set $iface cursor-theme macOS
gsettings set $iface font-hinting none
gsettings set $iface font-antialiasing grayscale
gsettings set org.gnome.desktop.sound theme-name ocean
# GTK close button (4.6 hides it: ':'); 'original' app icon set = MacTahoe (Papercraft/Arcade switch to Adwaita).
gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:close'
omarchy icons set original >/dev/null 2>&1 || true
hyprctl setcursor macOS 24 >/dev/null 2>&1 || true

# ---------------------------------------------------------------- apply
# A re-run (omaglass update) keeps the theme you are on, unless --theme says otherwise.
((rerun && !THEME_SET)) && THEME=none
[[ $THEME == none ]] && THEME=$(cat ~/.local/state/omarchy/current/theme.name)
# Omaglass at night is Omaglass Night (auto-appearance: sunset/sunrise for the weather city).
[[ $THEME == omaglass && $(~/.config/omarchy/polish-bin/auto-appearance --print 2>/dev/null) == night* ]] && THEME=omaglass-night
step "Applying theme $THEME"
# Runs the theme-set hooks: shell glass tokens, GTK/Qt colors, fonts, icons.
# Re-applying the theme you are on moves Omarchy to its next wallpaper: keep the one on screen.
bg=; [[ $THEME == "$(cat ~/.local/state/omarchy/current/theme.name 2>/dev/null)" ]] && bg=$(readlink -f ~/.local/state/omarchy/current/background)
omarchy theme set "$THEME"
[[ -f $bg && $(readlink -f ~/.local/state/omarchy/current/background) != "$bg" ]] && omarchy-theme-bg-set "$bg"
hyprctl reload >/dev/null
omarchy restart shell >/dev/null 2>&1 || warn "The shell did not restart (screen locked?): run omarchy restart shell"
errs=$(hyprctl configerrors)
if [[ -n ${errs//[[:space:]]/} ]]; then warn "Hyprland config errors:"; echo "$errs"; fi

step "Done"
echo "Log out and back in once so the cursor, fonts and env (FREETYPE_PROPERTIES) reach every app."
echo "Themes: omarchy theme set omaglass | omaglass-night (or any Omarchy theme)"
echo "Wallpapers: omarchy background (families keep their picture across light/dark)"
if ((OWNER)); then echo "Dark Gmail/Maps/Translate: chrome://extensions → Developer mode → Load unpacked → ~/.local/share/omarchy-google-dark"; fi
