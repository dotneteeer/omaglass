#!/usr/bin/env bash
# Install Punto Switcher for Hyprland (Omarchy). Re-running is safe.
set -euo pipefail
cd "$(dirname "$0")"

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

for cmd in cc make curl python3 wl-paste hyprctl; do
	command -v "$cmd" >/dev/null || die "missing '$cmd' (wl-paste is in wl-clipboard)"
done

say "Building"
make
make test

say "Installing to ~/.local"
make install
mkdir -p ~/.config/punto
[[ -f ~/.config/punto/config ]] || cp config.example ~/.config/punto/config

say "Permissions (needs sudo once)"
# Read keyboards: the 'input' group. Type corrections: /dev/uinput for that group.
RULE=/etc/udev/rules.d/99-punto-uinput.rules
if [[ ! -f $RULE ]]; then
	echo 'KERNEL=="uinput", SUBSYSTEM=="misc", GROUP="input", MODE="0660", OPTIONS+="static_node=uinput"' |
		sudo tee "$RULE" >/dev/null
	echo uinput | sudo tee /etc/modules-load.d/uinput.conf >/dev/null
	sudo modprobe uinput || true
	sudo udevadm control --reload-rules
	sudo udevadm trigger --name-match=uinput || true
fi
NEED_RELOGIN=0
if ! id -nG "$USER" | grep -qw input; then
	sudo usermod -aG input "$USER"
	NEED_RELOGIN=1
fi
# Membership exists in /etc/group but not yet in this login session?
id -nG | grep -qw input || NEED_RELOGIN=1

say "Hyprland key bindings"
BINDINGS=~/.config/hypr/bindings.lua
if [[ -f $BINDINGS ]] && ! grep -q 'punto convert-word' "$BINDINGS"; then
	cat >>"$BINDINGS" <<'EOF'

-- Punto Switcher (installed by punto/install.sh)
o.bind("Pause", "Punto: convert last word", "punto convert-word")
o.bind("SHIFT + Pause", "Punto: convert selection", "punto convert-selection")
o.bind("ALT + Pause", "Punto: swap case of selection", "punto case")
o.bind("ALT + Scroll_Lock", "Punto: transliterate selection", "punto translit")
EOF
	echo "  added Pause / Shift+Pause / Alt+Pause / Alt+Scroll_Lock to $BINDINGS"
fi

say "Service"
systemctl --user daemon-reload
systemctl --user enable punto.service >/dev/null
if [[ $NEED_RELOGIN == 1 ]]; then
	echo
	echo "  Log out and back in once (new 'input' group membership), then punto starts by itself."
else
	systemctl --user restart punto.service
	sleep 0.5
	systemctl --user --no-pager status punto.service | head -5 || true
fi

case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) echo "  note: add ~/.local/bin to PATH for the 'punto' command" ;; esac
say "Done. Try typing: ghbdtn vbh  →  привет мир"
