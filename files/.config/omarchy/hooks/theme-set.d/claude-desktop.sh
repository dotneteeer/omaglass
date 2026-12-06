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
# Window transparency (claude-desktop-extra) leaves page-coloured layers over .dframe-root,
# which already carries the alpha: the Code tab's .tiles-shell, the chat dock's bg-page masks,
# the right rail (.cds-pane-ground) and every transcript-surface layer (Code column, toolbar
# pills, composer band). Stacked they read as opaque, so they go clear.
                  "html .dframe-root :is(.tiles-shell,.bg-page,.in-data-cds-dock-masked\\:bg-page,.in-data-cds-dock-masked\\:bg-ground,.cds-pane-ground,"
                  "[class*=\"bg-[var(--epitaxy-transcript-surface\"]):not(#_){background:transparent!important}"
# Since 5.x the sidebar's nav scroller paints its own --df-web-sidebar-bg layer (own-scroll-layers).
                  "html .dframe-root .dframe-sidebar .dframe-nav-scroll:not(#_),html .dframe-root:not([data-collapsed]) .dframe-sidebar .dframe-sidebar-body:not(#_){background:transparent!important}"
# Collapsed, the sidebar peeks on hover as a panel over the chat: it needs a solid fill.
                  "html .dframe-root[data-collapsed] .dframe-sidebar .dframe-sidebar-body:not(#_){background:hsl(var(--bg-100))!important}"
# Same for the chat/Code scrollers: their own-scroll-layer paints the page colour as a "local" bg.
                  "html .dframe-root :is(.own-scroll-layer,.own-scroll-layer-in-host,.epitaxy-own-scroll-layer):not(#_){background:transparent!important}"
# Sticky page headers (Artifacts, Projects…) lay a bg-bg-100 plate plus a fade strip under the title.
                  "html header[data-testid=page-header] > .pointer-events-none:is(.bg-bg-100,.from-bg-100):not(#_){display:none!important}"
# Since 5.x that plate is a [data-cds-part=page-header-ground] sibling (0.85 page colour + blur),
# and the 36px title strip (.dframe-chrome-bar) carries an engine-glass tint: both read as bands.
                  "html [data-cds-part=page-header-ground]:not(#_){display:none!important}"
                  "html .dframe-root .dframe-chrome-bar:not(#_){background:transparent!important;box-shadow:none!important}"
# Floating cards over the chat (the "Session activity" card behind the top-right button) are
# bg-surface-2, which the see-through window leaves without a fill: the chat text read through.
                  "html .dframe-root :is(aside.bg-surface-2,.bg-surface-2.shadow-field-drop):not(#_){background:hsl(var(--bg-100))!important}"
# The chat chin hides scrolled text with a 32px page-colour ring: square strips beside the input.
                  "html .dframe-root :is([class*=\"0_0_0_32px_var(--cds-page-bg)\"],[class*=\"0_0_0_32px_var(--cds-ground\"]):not(#_){box-shadow:none!important}"
# Since 5.11 the chin itself (toolbar row under the input) is bg-ground: a solid block.
                  "html .dframe-root [data-chat-input-container] [class*=\"--cmp-chin-start\"].bg-ground:not(#_){background:transparent!important}"
# The scroll-fade strips are page-colour gradients the patch dims to 0.35 - a grey haze over
# a see-through window. backdrop-filter is no substitute: on a transparent window Chromium
# lays the blurred backdrop over the original, doubling the alpha into a light band.
                  "html .dframe-root :is(.scroll-fade-strip-top,.scroll-fade-strip-bottom):not(#_){opacity:0!important}"
# Instead the Code transcript scroller is masked: content fades out over 32px above the
# composer band (76px) and under the title row. The composer is a sibling laid over the
# scroller; :not(:has(...)) keeps the mask off any scroller that holds the input itself.
                  "html .dframe-root .epitaxy-chat-panel .overflow-y-auto[class*=\"contain:strict\"]:not(:has([contenteditable])):not(#_)"
                  "{mask-image:linear-gradient(transparent,#000 24px,#000 calc(100% - 108px),transparent calc(100% - 76px))}"
# In a chat the composer sits inside the scroller, so the mask goes on the column's other
# children and follows the viewport: a 100vh mask tile slid by a view() timeline. Over the
# cover range, mask-position-y calc(0% - 100vh) -> calc(100% + 100vh) keeps the tile's top
# exactly at the scrollport's top (the % term is element height minus 100vh). Explicit 0px
# inset: the default (auto) takes the scroller's scroll-padding-top and shifts the tile ~45px.
                  "@keyframes cdb-chat-mask{from{mask-position:0 calc(0% - 100vh)}to{mask-position:0 calc(100% + 100vh)}}"
                  "html .dframe-root :has(> [data-chat-input-container]):not(.epitaxy-chat-panel *) > :not([data-chat-input-container]):not(#_)"
                  "{mask-image:linear-gradient(transparent,#000 40px,#000 calc(100% - 122px),transparent calc(100% - 90px));"
                  "mask-size:100% 100vh;mask-repeat:no-repeat;animation:cdb-chat-mask linear both;animation-timeline:view(block 0px 0px);"
# mask-position can't animate on the compositor, so a fast fling outran the mask for a frame.
# A fixed-attachment background forces main-thread scrolling: scroll and mask land together.
                  "background-image:linear-gradient(#0000,#0000)!important;background-attachment:fixed!important}"
# 5.x CDS Switch fills its checked track with --cds-fill-accent, which the neutral (gray)
# accent role turns into a near-white track behind the white knob: on/off looked the same.
                  "html [data-cds=Switch]:is([data-checked],[data-indeterminate]):not(#_){background-color:hsl(var(--accent-100,210 70.9% 51.6%))!important;--cds-switch-knob:#fff!important}"
                  "::-webkit-scrollbar-thumb{background:hsl(var(--text-500) / 0.4)!important}"
                  "::-webkit-scrollbar-thumb:hover{background:hsl(var(--text-500) / 0.6)!important}")
json.dump(v, sys.stdout, indent=1)
PY
