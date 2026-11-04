#!/usr/bin/env bash
# Build and install Omarchy Calculator from this source tree — no package manager needed.
#
#   ./install.sh                     install to ~/.local (no sudo)
#   ./install.sh --prefix /usr/local install system-wide (asks for sudo)
#   ./install.sh --uninstall [--prefix DIR]
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

PREFIX="$HOME/.local"
ACTION=install
while [ $# -gt 0 ]; do
  case "$1" in
    --prefix) PREFIX="$(readlink -m "$2")"; shift 2 ;;
    --uninstall) ACTION=uninstall; shift ;;
    -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

SUDO=""
mkdir -p "$PREFIX" 2>/dev/null || true
[ -w "$PREFIX" ] || SUDO=sudo

uninstall() {
  $SUDO rm -f \
    "$PREFIX/bin/omarchy-calculator" \
    "$PREFIX/share/applications/org.omarchy.Calculator.desktop" \
    "$PREFIX/share/metainfo/org.omarchy.Calculator.metainfo.xml" \
    "$PREFIX/share/icons/hicolor/scalable/apps/org.omarchy.Calculator.svg" \
    "$PREFIX/share/icons/hicolor/symbolic/apps/org.omarchy.Calculator-symbolic.svg" \
    "$PREFIX/share/glib-2.0/schemas/org.omarchy.calculator.gschema.xml" \
    "$PREFIX"/share/locale/*/LC_MESSAGES/omarchy-calculator.mo
  [ -d "$PREFIX/share/glib-2.0/schemas" ] && $SUDO glib-compile-schemas "$PREFIX/share/glib-2.0/schemas"
  echo "Removed Omarchy Calculator from $PREFIX"
}

if [ "$ACTION" = uninstall ]; then uninstall; exit 0; fi

# Build tools. Libraries (gtk4, libadwaita, gtksourceview5, libgee, libsoup3, mpfr, libmpc)
# are checked by meson, which names whatever is missing.
missing=()
for tool in meson ninja valac pkg-config glib-compile-schemas msgfmt git; do
  command -v "$tool" >/dev/null || missing+=("$tool")
done
if [ ${#missing[@]} -gt 0 ]; then
  echo "Missing build tools: ${missing[*]}" >&2
  echo "Arch/Omarchy: sudo pacman -S --needed meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libgee libsoup3 mpfr libmpc" >&2
  exit 1
fi

# Prefer the system blueprint-compiler; otherwise meson fetches it as a subproject,
# whose uninstalled launcher needs its module on PYTHONPATH.
command -v blueprint-compiler >/dev/null || export PYTHONPATH="$PWD/subprojects/blueprint-compiler"

BUILD=build-release
wipe=()
[ -d "$BUILD" ] && wipe=(--wipe)
meson setup "$BUILD" "${wipe[@]}" --prefix "$PREFIX" --buildtype release \
  -Dgcalc=false -Dgci=false -Ddoc=false -Ddisable-introspection=true
meson compile -C "$BUILD"
$SUDO env PYTHONPATH="${PYTHONPATH:-}" meson install -C "$BUILD" --skip-subprojects

echo
echo "Installed: $PREFIX/bin/omarchy-calculator"
case ":$PATH:" in *":$PREFIX/bin:"*) ;; *) echo "Note: $PREFIX/bin is not in PATH." ;; esac
case "$PREFIX" in
  "$HOME/.local"|/usr|/usr/local) ;;
  *) echo "Note: add $PREFIX/share to XDG_DATA_DIRS, or GSettings won't find the schema." ;;
esac
echo "Omarchy: bind it to a key in ~/.config/hypr/bindings.conf, e.g."
echo "  bindd = , F4, Calculator, exec, omarchy-calculator"
