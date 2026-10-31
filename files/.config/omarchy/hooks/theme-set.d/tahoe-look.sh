#!/bin/bash
# macOS look: GTK theme for the "tahoe" theme; SF Pro UI font for every theme (polish-18).
# The macOS cursor is global for every theme (hypr/looknfeel.lua + ~/.icons/default).
GTK4=~/.config/gtk-4.0
iface=org.gnome.desktop.interface

if [[ $1 == "tahoe" || $1 == "tahoe-light" ]]; then
  if [[ $1 == "tahoe" ]]; then GTK=MacTahoe-Dark-solid CSS=gtk-dark.css; else GTK=MacTahoe-Light-solid CSS=gtk.css; fi
  SRC=/usr/share/themes/$GTK/gtk-4.0
  gsettings set $iface gtk-theme "$GTK"
  gsettings set $iface font-name "SF Pro Text 11"
  gsettings set $iface document-font-name "SF Pro Text 11"
  gsettings set $iface monospace-font-name "SF Mono 11"
  gsettings set org.gnome.desktop.wm.preferences button-layout "close:"
  # libadwaita apps only read ~/.config/gtk-4.0
  [[ -f $GTK4/gtk.css && ! -f $GTK4/gtk.css.pre-tahoe ]] && mv $GTK4/gtk.css $GTK4/gtk.css.pre-tahoe
  { echo "@import url(\"file://$SRC/$CSS\");"; cat $GTK4/gtk.css.pre-tahoe 2>/dev/null; } > $GTK4/gtk.css
  ln -sfn $SRC/assets $GTK4/assets
else
  gsettings set $iface font-name "SF Pro Text 11"
  gsettings set $iface document-font-name "SF Pro Text 12"
  gsettings set $iface monospace-font-name "Adwaita Mono 11"
  gsettings set org.gnome.desktop.wm.preferences button-layout "appmenu:close"
  [[ -L $GTK4/assets ]] && rm $GTK4/assets
  [[ -f $GTK4/gtk.css.pre-tahoe ]] && mv $GTK4/gtk.css.pre-tahoe $GTK4/gtk.css
fi
