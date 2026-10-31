#!/usr/bin/env bash
# Remove Punto Switcher. Keeps ~/.config/punto unless --purge.
set -uo pipefail

systemctl --user disable --now punto.service 2>/dev/null
rm -f ~/.config/systemd/user/punto.service ~/.local/bin/punto
systemctl --user daemon-reload

DATA=${XDG_DATA_HOME:-$HOME/.local/share}/punto
rm -f "$DATA/en.dict" "$DATA/ru.dict"

BINDINGS=~/.config/hypr/bindings.lua
if [[ -f $BINDINGS ]]; then
	sed -i '/^-- Punto Switcher (installed by punto\/install.sh)$/d; /"punto \(convert-word\|convert-selection\|case\|translit\)")$/d' "$BINDINGS"
fi

if [[ ${1:-} == --purge ]]; then
	rm -rf ~/.config/punto "$DATA"
	sudo rm -f /etc/udev/rules.d/99-punto-uinput.rules /etc/modules-load.d/uinput.conf
	sudo gpasswd -d "$USER" input
	echo "Removed udev rule and 'input' group membership (takes effect after re-login)."
fi
echo "Punto removed."
