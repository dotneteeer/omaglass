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

hg.config({
  -- Windows stay as they are; glass only on the shell layers listed below.
  enabled = false,
  default_theme = theme_mode(),
  default_preset = "liquid",
  -- 0 = resample on every frame; a 60 fps cap updated the glass every 12/24ms on a 165 Hz screen.
  layers = { enabled = true, live_resample_fps = 0 },
})

-- The Liquid Glass level (blur, rim, tint as global values, live): liquidglass-level.lua.
local theme_bg = dofile(os.getenv("HOME") .. "/.config/hypr/liquidglass-level.lua")

-- Apple-like: a lens rim that bends what is behind it, a soft wide bevel (a strong 1.5px bevel
-- read as a white outline over dark wallpaper; polish-23). No inherits: every key a preset sets
-- wins over hg.config, so blur_strength, refraction_strength, chromatic_aberration and
-- tint_color stay unset here and follow the level. The rest is pomme's with our changes.
hg.preset("liquid", {
  blur_iterations = 3,
  edge_thickness = 0.024,
  edge_thickness_px = 22,
  edge_height = 40,
  refraction_flow = 1.0,
  refraction_spread = 1.0,
  lens_distortion = 0.0,
  glass_opacity = 1.0,
  fresnel_strength = 0.35,
  fresnel_reflection = 0.25,
  fresnel_tint = 0.0,
  fresnel_color = 0xffffff00,
  specular_strength = 0.3,
  specular_angle = 0.0,
  bevel_strength = 0.3,
  bevel_size = 4,
  bevel_tint = 0.3,
  bevel_angle = 315,
  bevel_shadow = 0.25,
  dark = { brightness = 0.9, contrast = 0.9, saturation = 1.15, vibrancy = 0.2, vibrancy_darkness = 0, adaptive_dim = 0, adaptive_boost = 0 },
  light = { brightness = 1.08, contrast = 1.0, saturation = 1.2, vibrancy = 0.15, vibrancy_darkness = 0, adaptive_dim = 0, adaptive_boost = 0 },
})
-- The thin bar: no lens rim (it would just bend the bar's own edge), only light glass. The
-- macOS menu bar ignores the slider: fixed values.
hg.preset("liquid_bar", {
  inherits = "liquid", edge_height = 0, edge_thickness_px = 6, refraction_strength = 0.3,
  blur_strength = 2.5, chromatic_aberration = 0.4,
  dark = { tint_color = 0x1c1c1e8c }, light = { tint_color = theme_bg(0xb3, 0xf5f5f7b3) },
})
-- The dock's shelf (and its name tips and menus), as the macOS dock: a see-through tint that the
-- slider leaves as it is (on the Mac only its blur and rim change), more wallpaper than a card.
hg.preset("liquid_dock", {
  inherits = "liquid",
  dark = { tint_color = 0x1c1c1e59, brightness = 0.95, saturation = 1.2, vibrancy = 0.2 },
  light = { tint_color = theme_bg(0x66, 0xf5f5f766), brightness = 1.05, saturation = 1.25, vibrancy = 0.15 },
})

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
-- The dock's shelf (and its name tips and menus) as Liquid Glass cards (preset liquid_dock).
hg.layer("omarchy-dock", { preset = "liquid_dock", mask_mode = "contour", mask_threshold = 0.12, mask_feather = 0.04 })
-- Omarchy 4.5 popups that sit over windows: give them the same card glass, otherwise their
-- 0.2-alpha wash lets the text behind read through (reminder prompt, clipboard, emojis…).
for _, ns in ipairs({ "omarchy-reminders", "omarchy-clipboard", "omarchy-emojis", "omarchy-image-selector", "omarchy-polkit", "omarchy-network-qr", "omarchy-dock-apps", "omarchy-glass" }) do
  hg.layer(ns, card)
end
