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
  layers = { enabled = true, live_resample_fps = 60 },
})

-- Apple-like: little blur, a lens rim that bends what is behind it, a soft wide bevel
-- (a strong 1.5px bevel read as a white outline over dark wallpaper; polish-23).
hg.preset("liquid", {
  inherits = "pomme",
  blur_strength = 1.2,
  blur_iterations = 2,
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
  dark = { tint_color = 0x1c1c1e8c, brightness = 0.9, saturation = 1.15, vibrancy = 0.2 },
  -- tints ~55%: at 20% light text sat on white windows unreadable (polish-33)
  light = { tint_color = 0xf5f5f78c, brightness = 1.08, saturation = 1.2, vibrancy = 0.15 },
})
-- The thin bar: no lens rim (it would just bend the bar's own edge), only light glass.
hg.preset("liquid_bar", { inherits = "liquid", edge_height = 0, edge_thickness_px = 6, refraction_strength = 0.3 })

-- Cards in full-screen layers: contour gives every card its own rim. Threshold sits above the
-- cards' QML shadows (glass-tokens hook keeps them faint) and below the glass fill.
local card = { mask_mode = "contour", mask_threshold = 0.12, mask_feather = 0.04 }
hg.layer("omarchy-menu", card)
hg.layer("omarchy-osd", card)
hg.layer("omarchy-notifications", card)
hg.layer("omarchy-bar", { preset = "liquid_bar", mask_threshold = 0.18, mask_feather = 0 })
-- Bar menus (audio, network, calendar…) are full-screen overlay layers, one card each.
hg.layer("omarchy-keyboard-panel", card)
-- Omarchy 4.5 popups that sit over windows: give them the same card glass, otherwise their
-- 0.2-alpha wash lets the text behind read through (reminder prompt, clipboard, emojis…).
for _, ns in ipairs({ "omarchy-reminders", "omarchy-clipboard", "omarchy-emojis", "omarchy-image-selector", "omarchy-polkit", "omarchy-network-qr", "omarchy-dock-apps", "omarchy-dock" }) do
  hg.layer(ns, card)
end
