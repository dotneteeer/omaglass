-- Real Liquid Glass for shell layers (menu, OSD, notifications, bar and its menus) via the hyprglass plugin:
-- edge refraction (lens rim), specular light, live resampling of what is behind the glass.
-- Built from ~/.local/share/hyprglass/src (branch hyprland-0.56); rebuild with `make` there after a Hyprland update.
-- Turn off: drop require("hypr.liquidglass") in looknfeel.lua, then `hyprctl plugin unload` it.

local so = os.getenv("HOME") .. "/.local/share/hyprglass/src/hyprglass.so"
local f = io.open(so)
if not f then return end
f:close()
hl.plugin.load(so)
if not hl.plugin.hyprglass then return end
local hg = hl.plugin.hyprglass

local function theme_mode()
  local t = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme/colors.toml")
  if not t then return "dark" end
  local mode = "dark"
  for line in t:lines() do
    local v = line:match('^mode%s*=%s*"([^"]+)"')
    if v then mode = v break end
  end
  t:close()
  return mode == "light" and "light" or "dark"
end

-- The theme's background colour as 0xRRGGBBAA, for the light glass tint.
local function theme_bg(alpha, fallback)
  local t = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme/colors.toml")
  if not t then return fallback end
  local hex
  for line in t:lines() do
    hex = line:match('^background%s*=%s*"#?(%x%x%x%x%x%x)')
    if hex then break end
  end
  t:close()
  return hex and (tonumber(hex, 16) * 256 + alpha) or fallback
end

-- Liquid Glass look, as macOS's Appearance setting (polish-bin/glass): "clear" (default) or
-- "tinted", a denser tint over what is behind. tint(clear_alpha, tinted_alpha) picks one.
local tinted = false
do
  local g = io.open(os.getenv("HOME") .. "/.local/state/omaglass/glass")
  if g then tinted = g:read("l") == "tinted"; g:close() end
end
local function tint(clear, dense) return tinted and dense or clear end

hg.config({
  -- Windows stay as they are; glass only on the shell layers listed below.
  enabled = false,
  default_theme = theme_mode(),
  default_preset = "liquid",
  -- 0 = resample on every frame; a 60 fps cap updated the glass every 12/24ms on a 165 Hz screen.
  layers = { enabled = true, live_resample_fps = 0 },
})

-- Apple-like: little blur, a lens rim that bends what is behind it, a soft wide bevel
-- (a strong 1.5px bevel read as a white outline over dark wallpaper; polish-23).
hg.preset("liquid", {
  inherits = "pomme",
  -- 1.2 / 2 left text and window chrome under a card legible (app grid over windows).
  blur_strength = tint(2.5, 4),
  blur_iterations = 3,
  edge_thickness_px = 22,
  edge_height = 40,
  refraction_strength = 1.0,
  chromatic_aberration = 0.4,
  fresnel_strength = 0.35,
  fresnel_reflection = 0.25,
  specular_strength = 0.3,
  bevel_strength = 0.3,
  bevel_size = 4,
  bevel_tint = 0.3,
  bevel_shadow = 0.25,
  dark = { tint_color = 0x1c1c1e00 + tint(0x8c, 0xd9), brightness = 0.9, saturation = 1.15, vibrancy = 0.2 },
  -- tints ~55%: at 20% light text sat on white windows unreadable (polish-33).
  -- Light: the theme's own background at 70% instead of a neutral grey at 55%, so a card
  -- over a light window reads as the theme's paper, not as a grey film.
  light = { tint_color = theme_bg(tint(0xb3, 0xe8), 0xf5f5f7b3), brightness = 1.08, saturation = 1.2, vibrancy = 0.15 },
})
-- The thin bar: no lens rim (it would just bend the bar's own edge), only light glass.
hg.preset("liquid_bar", { inherits = "liquid", edge_height = 0, edge_thickness_px = 6, refraction_strength = 0.3 })

-- Cards in full-screen layers: contour gives every card its own rim. Threshold sits above the
-- cards' QML shadows (glass-tokens hook keeps them faint) and below the glass fill.
local card = { mask_mode = "contour", mask_threshold = 0.12, mask_feather = 0.04 }
hg.layer("omarchy-menu", card)
hg.layer("omarchy-osd", card)
hg.layer("omarchy-notifications", card)
-- Only a glassy bar: a clear bar (background none) is just text over the wallpaper, and the
-- contour mask would put glass on the glyphs themselves (hollow, rimmed letters). The flag is
-- Omarchy's own; `omarchy bar background` reloads Hyprland when it comes or goes.
local glassy = io.open((os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/omarchy/toggles/hypr/bar-glassy.lua")
if glassy then
  glassy:close()
  hg.layer("omarchy-bar", { preset = "liquid_bar", mask_threshold = 0.18, mask_feather = 0 })
end
-- Bar menus (audio, network, calendar…) are full-screen overlay layers, one card each.
hg.layer("omarchy-keyboard-panel", card)
-- The dock's shelf (and its name tips and menus) as Liquid Glass cards, as macOS Tahoe's dock.
-- A see-through tint, as the macOS dock: more of the wallpaper shows than through a menu card.
hg.preset("liquid_dock", {
  inherits = "liquid",
  dark = { tint_color = 0x1c1c1e00 + tint(0x59, 0xb3), brightness = 0.95, saturation = 1.2, vibrancy = 0.2 },
  light = { tint_color = theme_bg(tint(0x66, 0xcc), 0xf5f5f766), brightness = 1.05, saturation = 1.25, vibrancy = 0.15 },
})
hg.layer("omarchy-dock", { preset = "liquid_dock", mask_mode = "contour", mask_threshold = 0.12, mask_feather = 0.04 })
-- Omarchy 4.5 popups that sit over windows: give them the same card glass, otherwise their
-- 0.2-alpha wash lets the text behind read through (reminder prompt, clipboard, emojis…).
for _, ns in ipairs({ "omarchy-reminders", "omarchy-clipboard", "omarchy-emojis", "omarchy-image-selector", "omarchy-polkit", "omarchy-network-qr", "omarchy-dock-apps" }) do
  hg.layer(ns, card)
end
