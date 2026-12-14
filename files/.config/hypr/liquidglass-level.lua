-- Liquid Glass level, as macOS Golden Gate's Appearance → Liquid Glass slider: 0 clear … 100 tinted,
-- 50 (the middle notch) by default. Measured off a MacBook's screenshots at 0/25/50/75/100
-- (2026-12-14): the panels' white wash goes from letting 68% of the backdrop through to 32%, the
-- blur doubles (sigma 10 → 20 pt) and the lens rim flattens; the dock only blurs more.
-- Only global hyprglass values here: unlike hg.preset() (staged until the next config reload),
-- hg.config() applies at once, so polish-bin/glass re-runs this file (hyprctl eval dofile) to
-- move the slider live. The presets (liquidglass.lua) leave these keys unset so they come from
-- here. Never load the plugin or index hl.plugin.<name> before it is loaded: that hangs
-- Hyprland (2026-12-14). Returns theme_bg for liquidglass.lua.
local hg = hl.plugin.hyprglass
local level = 0.5
do
  local g = io.open(os.getenv("HOME") .. "/.local/state/omaglass/glass")
  if g then
    local v = g:read("l") or ""
    g:close()
    level = v == "tinted" and 1 or math.max(0, math.min(1, (tonumber(v) or 50) / 100))
  end
end
local function at(clear, tinted) return clear + (tinted - clear) * level end
local function alpha(clear, tinted) return math.floor(at(clear, tinted) * 255 + 0.5) end

-- The theme's background colour as 0xRRGGBBAA, for the light glass tint.
local function theme_bg(a, fallback)
  local t = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme/colors.toml")
  if not t then return fallback end
  local hex
  for line in t:lines() do
    hex = line:match('^background%s*=%s*"#?(%x%x%x%x%x%x)')
    if hex then break end
  end
  t:close()
  return hex and (tonumber(hex, 16) * 256 + a) or fallback
end

hg.config({
  -- blur_strength 1.9 … 3.8 is a gaussian of ~13 … 26 px (3 passes of radius 12*strength/3); on
  -- the glass it measured as the Mac's 10 … 20 pt (the rim bends part of it back).
  blur_strength = at(1.9, 3.8),
  refraction_strength = at(1.0, 0.5),
  chromatic_aberration = at(0.4, 0.1),
  -- Tint alphas: wider than the Mac's measured 68% … 32% of the backdrop through the panels, as
  -- the slider read too subtle next to the Mac (2026-12-14), most of all in dark over a dark
  -- wallpaper. The cards' own 0.2 QML wash keeps 0 readable.
  dark = { tint_color = 0x1c1c1e00 + alpha(0.0, 0.85) },
  light = { tint_color = theme_bg(alpha(0.10, 0.72), 0xf5f5f700 + alpha(0.10, 0.72)) },
})
return theme_bg
