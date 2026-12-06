#!/bin/bash
# Turn a stock Omarchy 4 into this setup: Firewatch / Firewatch Night themes plus the
# macOS-inspired look (glass rim, Liquid Glass shell, springs, SF fonts, MacTahoe icons,
# macOS cursor, Ocean sounds, cloned shell widgets, screenshot thumbnail, Spotlight-style file
# search, auto light/dark at sunrise/sunset), the app fixes (JetBrains) and the extras
# (Punto Switcher, Omarchy Calculator, Gmail PWA, printing helper, Loupe as image viewer).
#
# Usage: ./install.sh [--theme firewatch|firewatch-night] [--no-root] [--no-glass] [--no-punto]
#   --no-root   skip sudo steps (slurp wrapper, UI memory protection, Chrome policy dir, A4 locale)
#   --no-glass  don't build the hyprglass plugin (shell keeps plain blur)
#   --no-punto  skip Punto Switcher (its install needs sudo once: uinput rule + input group)
# Safe to re-run. Everything it overwrites is saved to ~/.local/state/omarchy-firewatch/backup-*.tgz first.
# Afterwards `firewatch off` / `firewatch on` switch between stock Omarchy and this setup (see README).
set -euo pipefail

HERE=$(dirname "$(readlink -f "$0")")
SRC=$HERE/files  # mirrors $HOME
EXTRA=$HERE/extra
THEME=firewatch ROOT=1 GLASS=1 PUNTO=1
while (($#)); do
  case $1 in
    --theme) THEME=$2; shift ;;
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
[[ -d $SRC/.config/omarchy/themes/$THEME ]] || { echo "Unknown theme: $THEME" >&2; exit 1; }

# ---------------------------------------------------------------- backup
step "Backing up files that will be replaced"
B=~/.local/state/omarchy-firewatch
mkdir -p "$B"
mapfile -t existing < <(cd "$SRC" && find . -type f -o -type l | sed 's|^\./||' | while read -r f; do [[ -e ~/$f || -L ~/$f ]] && echo "$f"; done)
existing+=(.config/omarchy/shell.toml .config/gtk-3.0/gtk.css .config/gtk-4.0/omarchy-tokens.css .config/mimeapps.list .config/uwsm/env)
(cd ~ && tar czf "$B/backup-$(date +%Y%m%d-%H%M%S).tgz" --ignore-failed-read "${existing[@]}" 2>/dev/null) || true
gsettings list-recursively org.gnome.desktop.interface > "$B/gsettings-$(date +%Y%m%d-%H%M%S).txt" || true
echo "saved to $B"

# ---------------------------------------------------------------- packages
step "Packages"
# poppler: PDF previews in the menu (polish-bin/menu-preview)
# swayidle: closes the screensaver on any input (polish-bin/screensaver-wake)
# Default apps (set under "Default apps"): loupe images, papers PDF + print preview (gtk settings.ini,
# print-file), gnome-text-editor text, file-roller archives, google-chrome browser, VS Code code files.
# Nautilus + sushi (Space preview) instead of 4.6's Folio; GTK file chooser with the fast-preview shim.
omarchy-pkg-drop folio omaview 2>/dev/null || true
omarchy-pkg-add nautilus nautilus-python sushi showtime decibels celluloid amberol
omarchy-pkg-add adw-gtk-theme ocean-sound-theme 7zip poppler python swayidle loupe papers gnome-text-editor file-roller inotify-tools
# Omarchy Calculator (F4) build deps: toolchain + libs (extra/calculator/src/install.sh checks the rest)
omarchy-pkg-add base-devel meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libsoup3 mpfr libmpc
# MacTahoe icons (themes' icons.theme), macOS cursor
omarchy-pkg-aur-add mactahoe-icon-theme-git apple_cursor google-chrome visual-studio-code-bin

# ---------------------------------------------------------------- files
step "Config files"
# Whole directories that are ours alone: replace, so stale files from older copies don't linger.
for d in $(cd "$SRC" && ls -d .config/omarchy/plugins/user.*) \
         .config/omarchy/themes/firewatch .config/omarchy/themes/firewatch-night \
         .config/omarchy/polish-bin .local/share/icons/polish-tiles; do
  rm -rf "${HOME:?}/$d"
done
(cd "$SRC" && tar cf - .) | (cd ~ && tar xf - --no-same-owner)
chmod +x ~/.config/omarchy/polish-bin/* ~/.config/omarchy/hooks/*/*.sh ~/.local/bin/{agent-bypass,omarchy-popover-dismiss,print-file} \
  ~/.local/share/nautilus-python/extensions/*.py
# `firewatch off|on|status` on PATH; this install is the "on" state.
ln -sfn "$HERE/firewatch" ~/.local/bin/firewatch
mkdir -p ~/.local/state/omarchy-firewatch && echo on > ~/.local/state/omarchy-firewatch/mode

# File chooser previews from the thumbnail cache, Space -> sushi (portal-gtk LD_PRELOAD drop-in).
FP=~/.local/lib/portal-fastpreview
gcc -shared -fPIC -O2 -o "$FP/fastpreview.so" "$FP/fastpreview.c" $(pkg-config --cflags --libs gtk+-3.0) -ldl ||
  { warn "fast-preview shim did not build: file chooser keeps stock previews"; rm -f ~/.config/systemd/user/xdg-desktop-portal-gtk.service.d/fastpreview.conf; }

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
for d in ~/.local/share/icons/MacTahoe-*; do gtk-update-icon-cache -f -q -t "$d" 2>/dev/null || true; done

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
  # Chrome follows the theme color (omarchy-theme-set-browser writes color.json here).
  sudo install -d -m755 /etc/opt/chrome/policies/managed
  # Keep Hyprland/quickshell in RAM under memory pressure: memory.low must be set on every parent.
  for u in user.slice "user-$UID.slice" "user@$UID.service"; do sudo systemctl set-property "$u" MemoryLow=4G; done
  # A4 paper: en_GB locale for LC_PAPER/LC_MEASUREMENT (uwsm env below) + libpaper default.
  if ! locale -a | grep -ix en_GB.utf8 >/dev/null; then
    sudo sed -i 's/^#\s*en_GB.UTF-8 UTF-8/en_GB.UTF-8 UTF-8/' /etc/locale.gen && sudo locale-gen >/dev/null
  fi
  echo a4 | sudo tee /etc/papersize >/dev/null
fi

# ---------------------------------------------------------------- Omarchy Calculator
step "Omarchy Calculator"
if [[ -x $EXTRA/calculator/src/install.sh ]]; then
  # Build in a scratch copy so the bundle stays clean; installs to ~/.local (no sudo).
  build=$(mktemp -d)
  cp -r "$EXTRA/calculator/src/." "$build"
  (cd "$build" && ./install.sh)
  rm -rf "$build"
else
  warn "No calculator source in $EXTRA/calculator (collect.sh copies it from ~/Work/ClaudeProjects); F4 will do nothing"
fi

# ---------------------------------------------------------------- Rider
# XWayland toolkit (native Wayland broke dialogs/focus on Hyprland) and the OpenGL pipeline
# (smooth at high refresh rates). Rider's popup rules live in hyprland.lua.
if [[ -s $EXTRA/rider.vmoptions ]]; then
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
    (cd "$build" && ./install.sh)
    rm -rf "$build"
    mkdir -p ~/.config/punto ~/.local/share/punto
    [[ -f $EXTRA/punto/config ]] && cp "$EXTRA/punto/config" ~/.config/punto/config
    [[ -f $EXTRA/punto/exceptions ]] && cp "$EXTRA/punto/exceptions" ~/.local/share/punto/exceptions
    systemctl --user restart punto.service 2>/dev/null || true
  else
    warn "No Punto source in $EXTRA/punto (collect.sh copies it from ~/Work/ClaudeProjects)"
  fi
fi

# ---------------------------------------------------------------- user services, apps
step "User services and app settings"
update-desktop-database ~/.local/share/applications 2>/dev/null || true
systemctl --user daemon-reload
# Appearance: Auto — light/dark theme pair at sunrise/sunset (location from the weather widget).
systemctl --user enable --now auto-appearance.timer >/dev/null 2>&1 || true
# "Downloaded" notifications (web-app windows have no toolbar for Chrome's own popup).
systemctl --user enable --now download-notify.service >/dev/null 2>&1 || true

# Claude Desktop (claude-desktop-extra) follows the theme via hooks/theme-set.d/claude-desktop.sh.
if [[ -d ~/.config/Claude ]]; then
  cfg=~/.config/Claude/claude-desktop-extra.jsonc
  if [[ ! -f $cfg ]]; then
    printf '{\n  "activeTheme": "omarchy"\n}\n' > "$cfg"
  elif ! grep -q '"activeTheme": *"omarchy"' "$cfg"; then
    cp "$cfg" "$cfg.pre-omarchy"
    if grep -q '"activeTheme"' "$cfg"; then sed -i -E 's/("activeTheme": *)"[^"]*"/\1"omarchy"/' "$cfg"
    else sed -i '0,/{/s//{\n  "activeTheme": "omarchy",/' "$cfg"; fi
  fi
fi

# Weather location (also drives auto-appearance); keep one the widget already has.
W=~/.local/state/omarchy/settings/weather.json
[[ -f $W || ! -f $EXTRA/weather.json ]] || install -Dm644 "$EXTRA/weather.json" "$W"

# ---------------------------------------------------------------- default apps
step "Default apps"
mimes_of() { sed -n 's/^MimeType=//p' "/usr/share/applications/$1" | tr ';' ' '; }
# Loupe opens every image type (hyprland.lua keeps it opaque).
xdg-mime default org.gnome.Loupe.desktop $(mimes_of org.gnome.Loupe.desktop) image/heif image/jpg image/pjpeg image/x-png image/x-bmp image/pbm image/x-targa
xdg-mime default org.gnome.Papers.desktop application/pdf
xdg-mime default org.gnome.TextEditor.desktop text/plain text/markdown text/x-log
# VS Code: code and unknown files (plain text, markdown, logs stay in Text Editor).
xdg-mime default com.microsoft.VSCode.desktop application/yaml application/x-yaml text/x-shellscript application/x-shellscript text/x-csrc \
  application/json text/x-python text/x-python3 application/javascript text/javascript application/x-typescript \
  text/css application/toml application/xml text/xml text/x-c++src text/x-c++hdr text/x-chdr \
  text/x-java text/x-go text/x-rust text/x-lua application/x-php application/sql application/octet-stream
xdg-mime default org.gnome.FileRoller.desktop $(mimes_of org.gnome.FileRoller.desktop)
xdg-mime default org.gnome.Nautilus.desktop inode/directory application/x-gnome-saved-search
# GNOME players next to Loupe: Showtime for every video type, Decibels for every audio file
# (also the aliases only mpv lists; playlists excluded). Celluloid and Amberol stay installed as alternatives.
media() { { mimes_of "$1"; mimes_of mpv.desktop 2>/dev/null; } | tr ' ' '\n' | grep "^$2/" | grep -vE 'mpegurl|scpls' | sort -u; }
xdg-mime default org.gnome.Showtime.desktop $(media org.gnome.Showtime.desktop video)
xdg-mime default org.gnome.Decibels.desktop $(media org.gnome.Decibels.desktop audio)
# Chrome is the browser; links still go through omarchy-browser.desktop (hyprland-mimeapps.list) to focus it.
xdg-settings set default-web-browser google-chrome.desktop 2>/dev/null || true
xdg-mime default google-chrome.desktop text/html application/xhtml+xml x-scheme-handler/about x-scheme-handler/unknown x-scheme-handler/mailto

# A4 and millimetres in print dialogs (read by uwsm at login; LANG stays as is).
locale -a | grep -ix en_GB.utf8 >/dev/null && for v in LC_PAPER LC_MEASUREMENT; do
  grep -qs "^export $v=" ~/.config/uwsm/env || { mkdir -p ~/.config/uwsm; echo "export $v=en_GB.UTF-8" >> ~/.config/uwsm/env; }
done

# Windows: Omarchy 4.5 Glassy mode (blur behind see-through windows; our blur override is gone).
omarchy hyprland window transparency glassy >/dev/null 2>&1 || true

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
step "Applying theme $THEME"
# Runs the theme-set hooks: shell glass tokens, GTK/Qt colors, fonts, icons, Claude colors.
omarchy theme set "$THEME"
hyprctl reload >/dev/null
omarchy restart shell >/dev/null 2>&1 || true
errs=$(hyprctl configerrors)
if [[ -n ${errs//[[:space:]]/} ]]; then warn "Hyprland config errors:"; echo "$errs"; fi

step "Done"
echo "Log out and back in once so the cursor, fonts and env (FREETYPE_PROPERTIES) reach every app."
echo "Switch themes: omarchy theme set firewatch | firewatch-night"
echo "Dark Gmail/Maps/Translate: chrome://extensions → Developer mode → Load unpacked → ~/.local/share/omarchy-google-dark"
