#!/bin/bash
# One-time, with sudo: sudo ./install-root.sh   (sudo ./install-root.sh remove to undo)
set -euo pipefail
HERE=$(dirname "$(readlink -f "$0")")
DST=/usr/local/share/omaglass/stock-ui
OLD=/usr/local/share/omaglass/stock-tooltips   # before the patch grew past tooltips
if [[ ${1:-} == remove ]]; then
  [[ -x $DST/apply ]] && OMAGLASS_STOCK_UI=$DST "$DST/apply" restore || true
  rm -f /etc/pacman.d/hooks/omaglass-stock-ui.hook; rm -rf "$DST"
  exit 0
fi
if [[ -d $OLD ]]; then
  "$OLD/apply" restore || true
  rm -f /etc/pacman.d/hooks/omaglass-stock-tooltips.hook; rm -rf "$OLD"
fi
# An update of the patch itself: the new diffs are made against stock, so first put stock back.
[[ -x $DST/apply ]] && OMAGLASS_STOCK_UI=$DST "$DST/apply" restore
install -d "$DST/patches" /etc/pacman.d/hooks
install -m644 "$HERE/PanelToolTip.qml" "$DST/"
install -m755 "$HERE/apply" "$HERE/sentence-case" "$HERE/secondary-text" "$DST/"
rm -f "$DST"/patches/*.diff; install -m644 "$HERE"/patches/*.diff "$DST/patches/"
install -m644 "$HERE/omaglass-stock-ui.hook" /etc/pacman.d/hooks/
"$DST/apply"
echo "Done. Restart the shell: omarchy-restart-shell"
