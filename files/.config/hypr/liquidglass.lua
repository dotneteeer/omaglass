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

-- Presets (liquid, liquid_bar, liquid_dock) and the Liquid Glass level: liquidglass-level.lua.
dofile(os.getenv("HOME") .. "/.config/hypr/liquidglass-level.lua")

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
