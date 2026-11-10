#!/bin/bash
# Claude Desktop (claude-desktop-extra) follows the current theme's colors.toml.
# Writes ~/.config/Claude/themes.d/omarchy.json; the app watches that dir and recolors live
# (needs "activeTheme": "omarchy" in claude-desktop-extra.jsonc). Tahoe themes get stock Claude.
# Safe to run by hand: bash claude-desktop.sh <theme>
COLORS=${COLORS:-~/.local/state/omarchy/current/theme/colors.toml}
OUT=~/.config/Claude/themes.d/omarchy.json
mkdir -p "${OUT%/*}"

if [[ $1 == tahoe* ]] || [[ ! -f $COLORS ]]; then
  echo '{}' > "$OUT.tmp" && mv "$OUT.tmp" "$OUT"
  exit 0
fi

python3 - "$COLORS" > "$OUT.tmp" <<'PY' && mv "$OUT.tmp" "$OUT"
import colorsys, json, re, sys
c = dict(re.findall(r'^(\w+)\s*=\s*"#?([0-9a-fA-F]{6})', open(sys.argv[1]).read(), re.M))
rgb = lambda h: [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
def mix(a, b, t):  # t of b over a
    return "".join(f"{round((x + (y - x) * t) * 255):02x}" for x, y in zip(rgb(a), rgb(b)))
def hsl(h):
    h_, l, s = colorsys.rgb_to_hls(*rgb(h))
    return f"{h_ * 360:.0f} {s * 100:.1f}% {l * 100:.1f}%"
bg, fg = c["background"], c["foreground"]
g = lambda k, d: c.get(k, d)
acc = g("accent", g("blue", "0a84ff"))
lum = sum(w * x for w, x in zip((0.2126, 0.7152, 0.0722), rgb(acc)))
onacc = "1a1a1a" if lum > 0.45 else "ffffff"
red, green = g("red", "c0392b"), g("green", "2e7d32")
warn = g("orange", g("yellow", "b26a00"))
bgs = [g("lighter_background", bg), bg, g("dark_background", mix(bg, fg, .04)),
       g("darker_background", mix(bg, fg, .08)), mix(bg, fg, .14), mix(bg, fg, .2)]
# Stock dark mode ends the scale at black (bg-400/500 = 0 0% 0%, e.g. the selected chat row);
# mixing toward fg made those rows a light band.
if re.search(r'^mode\s*=\s*"dark"', open(sys.argv[1]).read(), re.M):
    bgs[4] = bgs[5] = mix(bgs[3], "000000", .5)
txt = [g("bright_foreground", fg), fg, g("light_foreground", fg), g("light_foreground", fg),
       g("dark_foreground", g("muted", fg)), g("muted", g("dark_foreground", fg))]
v = {}
for i, h in enumerate(bgs): v[f"--bg-{i}00"] = hsl(h)
for i, h in enumerate(txt): v[f"--text-{i}00"] = hsl(h)
for p in ("accent", "accent-pro"):
    for n in ("000", "100", "200"): v[f"--{p}-{n}"] = hsl(acc)
    v[f"--{p}-900"] = hsl(g("selection", mix(bg, acc, .2)))
del v["--accent-100"]  # usage ring + toggles: keep Claude's stock blue
# Brand marks (Claude spark, usage ring) keep Anthropic clay on every theme.
clay = "d97757"
for n in ("000", "100", "200"): v[f"--brand-{n}"] = hsl(clay)
v["--brand-900"] = hsl(mix(bg, clay, .2))
v["--accent-brand"] = hsl(clay)
for n in ("100", "200", "300", "400"): v[f"--border-{n}"] = hsl(fg)
for name, h in (("danger", red), ("warning", warn), ("success", green)):
    for n in ("000", "100", "200"): v[f"--{name}-{n}"] = hsl(h)
    v[f"--{name}-900"] = hsl(mix(bg, h, .18))
for n in ("100", "200", "300"): v[f"--oncolor-{n}"] = hsl(onacc)
for i, h in enumerate(txt[1:5]): v[f"--pictogram-{i + 1}00"] = hsl(h)
v.update({"--claude-accent-clay": "#" + clay, "--claude-foreground-color": "#" + fg,
          "--claude-background-color": "#" + bg, "--claude-secondary-color": "#" + txt[4],
          "--claude-border": f"#{acc}18", "--claude-border-300": f"#{acc}30",
          "--claude-border-300-more": f"#{acc}55", "--claude-text-100": "#" + fg,
          "--claude-text-200": "#" + txt[2], "--claude-text-400": "#" + txt[4],
          "--claude-text-500": "#" + txt[4], "--claude-description-text": "#" + txt[2]})
# The engine paints the composer chin (--cds-page-bg/--cds-surface-0) with bg-200, the
# sidebar tone; on a tinted palette that shows as a band under the chat input.
v["customCss"] = (":root,.cds-root,.epitaxy-root,[data-mode=dark],[data-mode=light]"
                  "{--cds-page-bg:hsl(var(--bg-100))!important;--cds-surface-0:hsl(var(--bg-100))!important}"
# claude-desktop-extra's custom-theme base CSS glows every hovered button (chat rows too) and
# rims dialogs/menus with --accent-brand, which stays clay here. :not(#_) outranks its selectors.
# Outermost popup only: a listbox nested in a dialog (project picker) got a second ring.
                  "[data-mode=dark] button:not([disabled]):not(#_):hover,.darkTheme button:not([disabled]):not(#_):hover{box-shadow:none!important}"
                  "[data-mode=dark] :is([role=dialog],[role=menu],[role=listbox]):not(#_):not(:is([role=dialog],[role=menu],[role=listbox]) *),.darkTheme :is([role=dialog],[role=menu],[role=listbox]):not(#_):not(:is([role=dialog],[role=menu],[role=listbox]) *)"
                  "{box-shadow:0 0 0 1px hsl(var(--text-500) / 0.25),0 8px 24px rgba(0,0,0,0.4)!important}"
                  ":is([role=dialog],[role=menu],[role=listbox]) :is([role=dialog],[role=menu],[role=listbox]):not(#_){box-shadow:none!important}"
# Its ::selection is clay at 0.3 alpha; overlapping line boxes stack it into a double band.
                  f":not(#_)::selection{{background:#{g('selection', mix(bg, acc, .3))}!important;color:#{g('selection_foreground', fg)}!important}}"
                  "::-webkit-scrollbar-thumb{background:hsl(var(--text-500) / 0.4)!important}"
                  "::-webkit-scrollbar-thumb:hover{background:hsl(var(--text-500) / 0.6)!important}")
json.dump(v, sys.stdout, indent=1)
PY
