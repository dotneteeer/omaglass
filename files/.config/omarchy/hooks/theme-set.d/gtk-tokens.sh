#!/bin/bash
# GTK3/GTK4/Qt apps follow the current theme's colors.toml (adw-gtk3 + libadwaita named colors).
# Writes ~/.config/gtk-4.0/omarchy-tokens.css and ~/.config/gtk-3.0/gtk.css; tahoe themes keep MacTahoe.
# Qt follows via QT_QPA_PLATFORMTHEME=gtk3. Safe to run by hand: bash gtk-tokens.sh <theme>
COLORS=${COLORS:-~/.local/state/omarchy/current/theme/colors.toml}
G3=~/.config/gtk-3.0 G4=~/.config/gtk-4.0
mkdir -p $G3 $G4

if [[ $1 == tahoe* ]] || [[ ! -f $COLORS ]]; then
  : > $G4/omarchy-tokens.css; : > $G3/gtk.css
  exit 0
fi

get() { local v; v=$(sed -nE "s/^$1[[:space:]]*=[[:space:]]*\"#?([0-9a-fA-F]{6}).*/\1/p" "$COLORS" | head -1); echo "#${v:-$2}"; }
bg=$(get background); fg=$(get foreground)
dbg=$(get dark_background ${bg#\#}); lbg=$(get lighter_background ${bg#\#})
acc=$(get accent 0a84ff); red=$(get red); green=$(get green); yellow=$(get yellow)
mode=$(sed -nE 's/^mode[[:space:]]*=[[:space:]]*"(.*)"/\1/p' "$COLORS")
# Text on accent: dark for light accents, white otherwise (relative luminance > 0.45)
lum=$(printf '%d %d %d' 0x${acc:1:2} 0x${acc:3:2} 0x${acc:5:2} | awk '{print ($1*0.2126+$2*0.7152+$3*0.0722)/255}')
afg=$(awk -v l=$lum 'BEGIN{print (l>0.45) ? "#1a1a1a" : "#ffffff"}')

css() {
  cat <<C
@define-color accent_color $acc;
@define-color accent_bg_color $acc;
@define-color accent_fg_color $afg;
@define-color destructive_bg_color $red;
@define-color destructive_color $red;
@define-color success_color $green;
@define-color warning_color $yellow;
@define-color error_color $red;
@define-color window_bg_color $bg;
@define-color window_fg_color $fg;
@define-color view_bg_color $lbg;
@define-color view_fg_color $fg;
@define-color headerbar_bg_color $bg;
@define-color headerbar_fg_color $fg;
@define-color headerbar_backdrop_color $bg;
@define-color sidebar_bg_color $dbg;
@define-color sidebar_fg_color $fg;
@define-color sidebar_backdrop_color $dbg;
@define-color secondary_sidebar_bg_color $bg;
@define-color card_bg_color $lbg;
@define-color card_fg_color $fg;
@define-color popover_bg_color $lbg;
@define-color popover_fg_color $fg;
@define-color dialog_bg_color $bg;
@define-color dialog_fg_color $fg;
C
}

{ css; cat <<C
:root { --accent-bg-color: $acc; --accent-fg-color: $afg; --accent-color: $acc; --window-bg-color: $bg; --window-fg-color: $fg; --view-bg-color: $lbg; --view-fg-color: $fg; --headerbar-bg-color: $bg; --sidebar-bg-color: $dbg; --card-bg-color: $lbg; --popover-bg-color: $lbg; --dialog-bg-color: $bg; }
C
} > $G4/omarchy-tokens.css
css > $G3/gtk.css

# GTK3/Qt theme that honours the named colors (runs after omarchy-theme-set-gnome)
if [[ -d /usr/share/themes/adw-gtk3 ]]; then
  [[ $mode == light ]] && t=adw-gtk3 || t=adw-gtk3-dark
  gsettings set org.gnome.desktop.interface gtk-theme $t
  # Chromium/Electron (Claude Desktop) guesses its mode from the gtk-theme name and keeps
  # a stale guess either way; a fresh portal color-scheme signal afterwards wins.
  [[ $mode == light ]] && cs=prefer-light || cs=prefer-dark
  sleep 0.5  # let Chromium finish its gtk-theme guess first
  gsettings set org.gnome.desktop.interface color-scheme default
  gsettings set org.gnome.desktop.interface color-scheme $cs
fi

# xdg-desktop-portal-gtk (file pickers) loads ~/.config/gtk-3.0/gtk.css only at start
systemctl --user try-restart xdg-desktop-portal-gtk.service
