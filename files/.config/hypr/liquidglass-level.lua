-- Liquid Glass level, as macOS Golden Gate's Appearance → Liquid Glass slider: 0 = clear
-- (default) … 100 = tinted, a denser tint over what is behind. tint(clear, dense) interpolates.
-- polish-bin/glass writes the state ("clear"/"tinted" from the old toggle read as 0/100) and
-- re-runs this file alone (hyprctl eval dofile) to apply it live. Only presets here: never load
-- the plugin or index hl.plugin.<name> before it is loaded, that hangs Hyprland (2026-12-14).
local hg = hl.plugin.hyprglass
local level = 0
do
  local g = io.open(os.getenv("HOME") .. "/.local/state/omaglass/glass")
  if g then
    local v = g:read("l") or ""
    g:close()
    level = v == "tinted" and 1 or math.max(0, math.min(1, (tonumber(v) or 0) / 100))
  end
end
local function tint(clear, dense)
  local v = clear + (dense - clear) * level
  return math.type(clear) == "integer" and math.floor(v + 0.5) or v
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

-- The dock's shelf (and its name tips and menus) as Liquid Glass cards, as macOS Tahoe's dock.
-- A see-through tint, as the macOS dock: more of the wallpaper shows than through a menu card.
hg.preset("liquid_dock", {
  inherits = "liquid",
  dark = { tint_color = 0x1c1c1e00 + tint(0x59, 0xb3), brightness = 0.95, saturation = 1.2, vibrancy = 0.2 },
  light = { tint_color = theme_bg(tint(0x66, 0xcc), 0xf5f5f766), brightness = 1.05, saturation = 1.25, vibrancy = 0.15 },
})
