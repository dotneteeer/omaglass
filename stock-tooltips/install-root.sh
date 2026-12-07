#!/bin/bash
# One-time, with sudo: sudo ./install-root.sh   (sudo ./install-root.sh remove to undo)
set -euo pipefail
HERE=$(dirname "$(readlink -f "$0")")
DST=/usr/local/share/omaglass/stock-tooltips
if [[ ${1:-} == remove ]]; then
  "$DST/apply" restore || true
  rm -f /etc/pacman.d/hooks/omaglass-stock-tooltips.hook; rm -rf "$DST"
  exit 0
fi
install -d "$DST" /etc/pacman.d/hooks
install -m644 "$HERE/PanelToolTip.qml" "$DST/"
install -m755 "$HERE/apply" "$DST/"
install -m644 "$HERE/omaglass-stock-tooltips.hook" /etc/pacman.d/hooks/
"$DST/apply"
echo "Done. Restart the shell: omarchy-restart-shell"
