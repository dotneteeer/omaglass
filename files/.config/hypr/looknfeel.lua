-- macOS-inspired look on top of Omarchy defaults: glass rim, squircles, shadows, springs.
-- Colors follow the current theme (colors.toml), so every theme gets the same look.

-- Read a value from the current theme's colors.toml.
local function theme_value(key, fallback)
  local f = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme/colors.toml")
  if not f then return fallback end
  for line in f:lines() do
    local v = line:match("^" .. key .. '%s*=%s*"#?([^"]+)"')
    if v then f:close() return v end
  end
  f:close()
  return fallback
end
local fg = theme_value("foreground", "ffffff"):sub(1, 6)
local dark = theme_value("mode", "dark") ~= "light"

-- Glass rim instead of a frame: specular light on the top edge fading to a darker bottom
-- edge. Light themes need the dark edge more, dark themes the highlight.
-- A/B against Omarchy 4.5 (2026-11-07): true = our squircle corners / spring motion,
-- false = Appearance > Window Corners and Omarchy's default animations.
local mac_corners = true
local mac_motion = true

local rim = dark
  and { colors = { "rgba(ffffff59)", "rgba(ffffff14)", "rgba(00000080)" }, angle = 135 }
  or { colors = { "rgba(ffffffcc)", "rgba(00000014)", "rgba(00000038)" }, angle = 135 }
local rim_inactive = dark and "rgba(ffffff1a)" or "rgba(0000001f)"
local shadow_active = dark and "rgba(00000080)" or "rgba(00000059)"
local shadow_inactive = dark and "rgba(00000040)" or "rgba(00000024)"

hl.config({
  general = {
    -- 4px grid.
    gaps_in = 4,
    gaps_out = 8,
    border_size = 1,
    col = {
      active_border = rim,
      inactive_border = rim_inactive,
    },
  },
  decoration = {
    -- One curvature for windows and shell surfaces (feeds the shell's Style.cornerRadius;
    -- controls shorter than 36px become capsules).
    rounding = mac_corners and 18 or nil,
    rounding_power = mac_corners and 3.5 or nil,
    -- No dimming; focus shows as a deeper shadow instead.
    dim_inactive = false,
    -- Scratchpad (Super+S) dimmed the bar, but hyprglass redraws the bar's glyph pixels
    -- undimmed: every letter got a white halo. Don't dim behind the special workspace.
    dim_special = 0,
    shadow = {
      enabled = true,
      range = 60,
      render_power = 4,
      offset = { 0, 20 },
      color = shadow_active,
      color_inactive = shadow_inactive,
    },
    -- Window blur comes from Omarchy's Glassy mode (omarchy hyprland window transparency glassy).
    -- The workspace behind an open scratchpad (Super+S) is blurred, as the glassy windows
    -- used to show it; windows are opaque now. Costs GPU only while the scratchpad is up.
    blur = { special = true },
  },
  -- During an animated resize Hyprland stretched the edge pixels of the old frame over the
  -- gap (text in Files turned into a barcode). Leave the gap plain.
  render = { expand_undersized_textures = false },
})

-- Same radius for every window (also overrides Omarchy's rounding 8 for popped windows).
if mac_corners then o.window(".*", { rounding = 18 }) end

-- macOS cursor for every theme (GTK: gsettings cursor-theme, X11: ~/.icons/default).
hl.env("XCURSOR_THEME", "macOS")
hl.env("HYPRCURSOR_THEME", "macOS")

-- Stem darkening (slightly heavier strokes); hinting/grayscale live in fontconfig/conf.d/20-render.conf.
hl.env("FREETYPE_PROPERTIES", "cff:no-stem-darkening=0 autofitter:no-stem-darkening=0")

-- Blur behind shell layers (bar, menus, notifications).
hl.layer_rule({ match = { namespace = "^omarchy-(clipboard|emojis|keyboard-panel|polkit|reminders|image-selector|dock-apps|network-qr)$" }, blur = true, blur_popups = true, ignore_alpha = 0.01 })
-- The bar only when glassy. A clear bar is bare text: blur under each glyph's edge pixels drew a
-- light halo round dark letters, and under a fading open-panel pill a white patch that stayed
-- opaque until the pill was gone. The flag is Omarchy's own, as in hypr/liquidglass.lua.
local glassy_bar = io.open((os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/omarchy/toggles/hypr/bar-glassy.lua")
if glassy_bar then
  glassy_bar:close()
  hl.layer_rule({ match = { namespace = "^omarchy-bar$" }, blur = true, blur_popups = true, ignore_alpha = 0.01 })
end
-- OSD, notifications and the menu draw their own soft shadow: blur only the glass (alpha ~0.6).
hl.layer_rule({ match = { namespace = "^omarchy-(osd|notifications|menu)$" }, blur = true, blur_popups = true, ignore_alpha = 0.5 })

-- Motion: movement on physical springs (SwiftUI model), opacity on beziers. Springs keep their
-- velocity when retargeted, so an interrupted move bends instead of restarting.
-- mass 1, stiffness = (2π/response)², damping = 4π·ζ/response.
-- macSmooth: Apple's no-bounce ease for fades, rim and layers.
hl.curve("macSmooth", { type = "bezier", points = { { 0.32, 0.72 }, { 0, 1 } } })
-- macReveal: slow start, so a neighbour has mostly made room before a new window shows.
hl.curve("macReveal", { type = "bezier", points = { { 0.55, 0 }, { 0.2, 1 } } })
-- ζ 1, response 0.3s: windows moving and resizing (0.38s took ~580ms to settle).
hl.curve("springSmooth", { type = "spring", mass = 1, stiffness = 438.6, dampening = 41.89 })
-- SwiftUI .snappy (ζ 0.86, response 0.34s): windows appearing.
hl.curve("springSnappy", { type = "spring", mass = 1, stiffness = 341.5, dampening = 31.79 })
-- No bounce, response 0.3s: windows leaving.
hl.curve("springQuick", { type = "spring", mass = 1, stiffness = 438.6, dampening = 41.89 })
-- ζ 0.9, response 0.3s: Spaces slide (ζ 1 / 0.45s crawled the last 10% for 470ms).
hl.curve("springSpaces", { type = "spring", mass = 1, stiffness = 438.6, dampening = 37.70 })

if mac_motion then for _, a in ipairs({
  { leaf = "workspaces", speed = 3.5, spring = "springSpaces", style = "slide" },
  { leaf = "specialWorkspaceIn", speed = 3.5, spring = "springSpaces", style = "slidevert" },
  { leaf = "specialWorkspaceOut", speed = 3.5, spring = "springSpaces", style = "slidevert" },
  { leaf = "windows", speed = 3.2, spring = "springSmooth" },
  -- Chrome/Electron redraw at their new size at once, so the neighbour snaps: the new window
  -- appears right away (short fade, slight growth) instead of showing wallpaper in the gap.
  { leaf = "windowsIn", speed = 3.5, spring = "springSnappy", style = "popin 94%" },
  { leaf = "windowsOut", speed = 2.5, spring = "springQuick", style = "popin 95%" },
  { leaf = "fadeIn", speed = 1.6, bezier = "macSmooth" },
  { leaf = "fadeOut", speed = 2.5, bezier = "macSmooth" },
  -- Focus: the rim cross-fades; the shadow switches at once (tiled windows touch, so a
  -- fading shadow got cut along the new top window's edge).
  { leaf = "border", speed = 3.5, bezier = "macSmooth" },
  { leaf = "fadeShadow", enabled = false },
  -- Shell layers are full-screen surfaces: popin would scale the whole layer. Fade only;
  -- the cards animate themselves in QML.
  { leaf = "layersIn", speed = 2.5, bezier = "macSmooth", style = "fade" },
  { leaf = "layersOut", speed = 2, bezier = "macSmooth", style = "fade" },
  { leaf = "fadeLayersIn", speed = 2.5, bezier = "macSmooth" },
  { leaf = "fadeLayersOut", speed = 2, bezier = "macSmooth" },
  { leaf = "fade", speed = 3, bezier = "macSmooth" },
  -- App popups (context menus, dropdowns): 250ms in, ~50ms out. A longer fade-out left the
  -- old bar tooltip on screen under the next one.
  { leaf = "fadePopupsIn", speed = 2.5, bezier = "macSmooth" },
  { leaf = "fadePopupsOut", speed = 0.5, bezier = "macSmooth" },
  -- Everything else (screen wake fade, new monitor, layers) on the same curve.
  { leaf = "global", speed = 5, bezier = "macSmooth" },
  { leaf = "layers", speed = 2.5, bezier = "macSmooth" },
  -- Super+Ctrl+Z zoom glides on the window spring.
  { leaf = "zoomFactor", speed = 3.2, spring = "springSmooth" },
}) do
  if a.enabled == nil then a.enabled = true end
  hl.animation(a)
end end

-- Rounded, hairline group tabs. Tabs sit over the wallpaper, so fixed white-on-dark pills.
hl.config({
  group = {
    col = {
      border_active = "rgba(" .. fg .. "cc)",
      border_inactive = "rgba(" .. fg .. "14)",
    },
    groupbar = {
      rounding = 8,
      gradient_rounding = 8,
      col = {
        active = "rgba(00000080)",
        inactive = "rgba(00000040)",
      },
      text_color_inactive = "rgba(ffffffb0)",
    },
  },
})

-- JetBrains under XWayland: popups and menus are separate floating windows, so
-- focusing one made the app behind it look inactive (dim, lighter opacity 0.96, dim rim).
-- While such a popup has focus, tag the app's other windows to keep them looking active.
local rim_str = table.concat(rim.colors, " ") .. " " .. rim.angle .. "deg"
o.window({ tag = "popup-hold" }, { no_dim = true, opacity = "0.985 0.985", border_color = rim_str .. " " .. rim_str })
o.window({ tag = "popup-noshadow" }, { no_shadow = true })

local function app_family(class)
  class = class or ""
  if class:match("^jetbrains%-") then return "jetbrains" end
end

local popup_open = false
local last_family = nil

hl.on("window.active", function(w)
  local family = w ~= nil and w.floating and app_family(w.class) or nil
  popup_open = family ~= nil
  -- Ordinary focus changes need none of this; re-tagging on every focus change cut off
  -- the border and shadow cross-fade.
  if family == nil and last_family == nil then return end
  local changed = family ~= last_family
  last_family = family
  -- The app's main window keeps full shadow while its popup has focus...
  if changed then
    hl.config({ decoration = { shadow = { color_inactive = family and shadow_active or shadow_inactive } } })
  end
  -- ...but only this app: other inactive windows would look focused. On close, keep their
  -- shadow hidden until it has faded back.
  local function set_noshadow(on)
    for _, other in ipairs(hl.get_windows()) do
      if not on or app_family(other.class) ~= family then
        hl.dispatch(hl.dsp.window.tag({
          tag = (on and "+" or "-") .. "popup-noshadow",
          window = "address:" .. other.address,
        }))
      end
    end
  end
  if family then
    set_noshadow(true)
  else
    hl.timer(function() if not popup_open then set_noshadow(false) end end, { timeout = 600, type = "oneshot" })
  end
  for _, other in ipairs(hl.get_windows()) do
    if app_family(other.class) then
      local hold = family ~= nil and app_family(other.class) == family and other.address ~= w.address
      hl.dispatch(hl.dsp.window.tag({
        tag = (hold and "+" or "-") .. "popup-hold",
        window = "address:" .. other.address,
      }))
    end
  end
end)

-- Liquid Glass on the shell layers (hyprglass plugin). Remove this line to go back to plain blur.
require("hypr.liquidglass")

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.

-- Omarchy 4.5 turned off Hyprland's layer animation for the OSD (its stock OSD animates in QML);
-- our user.osd clone relies on the layersIn/layersOut fade, so give it back.
hl.layer_rule({ match = { namespace = "^omarchy-osd$" }, no_anim = false, animation = "fade" })
