-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Personal Hyprland configuration below.

-- Opaque windows: the toggle's rule matches a tag that Omarchy adds by class in the same pass, so
-- a newly opened window kept 0.985/0.96 until the next reload (Hyprland 0.57). Match the classes too.
do
  local f = io.open(os.getenv("HOME") .. "/.local/state/omarchy/toggles/hypr/window-opaque.lua")
  if f then
    f:close()
    o.window("(omawrite|1[pP]assword|com\\.onepassword\\.OnePassword|org\\.gnome\\.Nautilus|folio|(org\\.localsend\\.)?localsend(_app)?)", { opacity = "1 1" })
  end
end

hl.config({ misc = { size_limits_tiled = true } })

-- Bar popups hold a focus grab: the screensaver opens unfocused and not
-- fullscreen, then quits (it exits when unfocused). Close the panels, then
-- focus and fullscreen it.
hl.on("window.open", function(w)
  if w.class ~= "org.omarchy.screensaver" then return end
  hl.exec_cmd([[bash -c 'omarchy menu close; qs ipc -n -p "$OMARCHY_PATH/shell" show | awk "/^target/{t=\$2} /function close\\(\\): void/{print t}" | while read -r t; do omarchy shell -q "$t" close; done']])
  hl.timer(function()
    local sel = "class:org.omarchy.screensaver"
    hl.dispatch(hl.dsp.focus({ window = sel }))
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = sel }))
  end, { timeout = 250, type = "oneshot" })
end)

-- Light themes: Glassy's stock blur (size 4, passes 2, brightness 0.75) is tuned for dark
-- themes. Over a light theme it greyed the lower half of every window (dark wallpaper
-- showing through at 0.75 brightness) and left the wallpaper's shapes readable. Wider,
-- brighter blur; the terminal's alpha is raised by the theme-set hook
-- light-density.sh. Dark themes keep the stock values. Runs after default.hypr.toggles,
-- which loads window-glassy.lua.
do
  local mode = "dark"
  local f = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme/colors.toml")
  if f then
    for line in f:lines() do
      local v = line:match('^mode%s*=%s*"([^"]+)"')
      if v then mode = v break end
    end
    f:close()
  end
  if mode == "light" then
    hl.config({ decoration = { blur = { size = 9, passes = 3, brightness = 1.05, vibrancy = 0.17 } } })
    -- A 60px shadow reaches across the 8px gap and greys the edge of the tiled neighbour
    -- (12% over 15px on a light window). 28px stays inside the gap and still tells the
    -- focused window from the rest.
    hl.config({ decoration = { shadow = { range = 28, offset = { 0, 10 } } } })
  end
end

-- Floating-workspace titlebars (omarchy-hyprland-titlebars): round hover behind the
-- buttons instead of Omarchy's square (button_rounding = -1 → circle), title in system font (SF Pro Text). Set after
-- workspace-layouts; the plugin reloads the config when it loads, so this runs again.
if hl.plugin.hyprbars then
  hl.config({ plugin = { hyprbars = { button_rounding = -1, bar_text_font = "SF Pro Text" } } })
end

-- No titlebar over windows that draw their own frame. Omarchy only exempts Chromium.
-- Wayland: "csd" = bar only for apps that ask for server-side decorations (foot, Qt);
-- GTK/libadwaita apps and Electron draw their own.
hl.window_rule({ match = { xwayland = false }, ["hyprbars:no_bar"] = "csd" })
-- XWayland: the plugin ignores X11's "no decorations" hint (splash screens, frameless
-- popups). x11-undecorated.sh reads _MOTIF_WM_HINTS on open and tags such windows.
hl.window_rule({ match = { tag = "x11-undecorated" }, ["hyprbars:no_bar"] = true })
hl.on("window.open", function(w)
  if not w.xwayland or (w.title or ""):match("^win%d+$") then return end
  hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/x11-undecorated.sh " .. w.pid)
end)

-- App rules and keybindings (Rider, calculator, Loupe, Gmail, Punto …): not part of Omaglass,
-- kept by `omaglass off` (which requires this file from the stock hyprland.lua). Loaded last.
require("hypr.apps")
