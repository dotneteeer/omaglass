# Omarchy Calculator

Fork of GNOME Calculator 51.1 (branch `main`; upstream GNOME = remote `upstream`, tag `51.1`).

Changes: only Calculator + Conversion modes (toggle in header bar), keypad shown by
default (toggle Ctrl+K), Google-style keypad, live preview, exact forms (13/29, 2√3, 2∛2, π/6)
via `lib/exact-form.vala`, `arcsin`/`arccos`/`arctan`/`arsinh`… names, `sqrt(` (typed or from the menu) shown as `√(`,
auto-format of input (`MathEquation.tidy`: spaces next to operators/brackets and repeated spaces dropped, ASCII `* / -` → `× ÷ −`; words keep one space),
digits grouped by spaces in input and results (`10000` → `10 000` as you type, `10 000` typed works; separator is always a space
whatever the locale, setting `show-thousands` on by default; cursor keeps its place, Backspace/Delete on a separator removes the digit behind it),
angle unit shown as a DEG/RAD badge in the display (click to switch) and a "Rad Deg" key with the active one highlighted. Keys always type as on the first (US) layout:
keycode → group 0 via `MathDisplay.latin_keyval`, IM bypassed (`gtk-im-context-simple`) so fcitx5 doesn't commit Cyrillic.
App id `org.omarchy.Calculator`, settings schema `org.omarchy.calculator`.

Gettext domain/project name `omarchy-calculator`, so it can sit next to GNOME Calculator.
Runs on any Linux desktop with GTK ≥ 4.17 and libadwaita ≥ 1.8.

## Install

```sh
./install.sh                      # → ~/.local, no sudo
./install.sh --prefix /usr/local  # system-wide
./install.sh --uninstall          # same --prefix as install
```

Arch package instead: `cd packaging/arch && makepkg -si` (builds the current checkout).

Build deps (Arch): `meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5
libsoup3 mpfr libmpc`. Without system `blueprint-compiler` meson fetches it as a subproject;
`install.sh` sets the `PYTHONPATH` it needs.

## Develop

```sh
meson setup build -Dgcalc=false -Dgci=false -Ddoc=false -Ddisable-introspection=true --prefix=$HOME/.local
export PYTHONPATH="$PWD/subprojects/blueprint-compiler"   # only if no system blueprint-compiler
ninja -C build && meson test -C build
meson install -C build --skip-subprojects
```

Hyprland: F4 → `omarchy-calculator` (`~/.config/hypr/bindings.lua`), float rule for
`org.omarchy.Calculator`, size 760×616 (`~/.config/hypr/hyprland.lua`). The window
keeps its size when the keypad (8×4, landscape) is toggled; the display takes the space.
Below 580px width an `Adw.Breakpoint` (`MathButtons.compact`) re-grids the keypad to portrait 4×8.
When the keypad doesn't fit (narrower than 360px, or portrait < 610px / landscape < 410px high) more breakpoints
(`MathWindow.keypad_fits`) hide it and the display takes the window; it returns once there is room.
`win.show-keypad` state = keypad actually shown; turning it on in a low window briefly raises
`width-/height-request` so the compositor grows a floating window to fit, else a toast asks to enlarge it.
Below 360px the header's mode toggle ellipsizes; below 290px it hides (Ctrl+M still switches),
history rows stack the answer under the equation (`HistoryView.slim`) and the display drops its
scrollbar and side margins (`MathDisplay.slim`); below 160px the keypad and menu buttons hide.
Minimum 60×190 = the real content minimum; tiled windows honour it via `misc.size_limits_tiled = true`
(no Hypr `min_size` rule).
