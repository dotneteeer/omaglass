-- Personal keybindings on top of Omarchy's. See all: omarchy menu keybindings --print
-- Change a default by unbinding it first, then binding the key again.

local polish = os.getenv("HOME") .. "/.config/omarchy/polish-bin/"

-- F10/F11/F12 as mute / volume down / volume up
o.bind("F10", "Mute", polish .. "volume-feedback mute-toggle", { locked = true })
o.bind("F11", "Volume down", polish .. "volume-feedback -2", { locked = true, repeating = true })
o.bind("F12", "Volume up", polish .. "volume-feedback +2", { locked = true, repeating = true })

-- Fn+F10/F11/F12 (keyboard sends XF86Audio*) -> real F10/F11/F12 to the focused window
local function send_plain_key(key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

hl.unbind("XF86AudioMute")
hl.unbind("XF86AudioLowerVolume")
hl.unbind("XF86AudioRaiseVolume")
o.bind("XF86AudioMute", "Real F10", send_plain_key("F10"), { locked = true })
o.bind("XF86AudioLowerVolume", "Real F11", send_plain_key("F11"), { locked = true })
o.bind("XF86AudioRaiseVolume", "Real F12", send_plain_key("F12"), { locked = true })

-- F4 opens the calculator
o.bind("F4", "Calculator", { launch = "omarchy-calculator" })

-- SUPER+SHIFT+CTRL+A launches the default agent with bypass permissions
hl.unbind("SUPER + SHIFT + CTRL + A")
o.bind("SUPER + SHIFT + CTRL + A", "Agent (bypass permissions)", "agent-bypass")

-- Punto Switcher (installed by punto/install.sh), only when it is installed.
local punto = io.open(os.getenv("HOME") .. "/.local/bin/punto")
if punto then
  punto:close()
  o.bind("Pause", "Punto: convert last word", "punto convert-word")
  o.bind("SHIFT + Pause", "Punto: convert selection", "punto convert-selection")
  o.bind("ALT + Pause", "Punto: swap case of selection", "punto case")
  o.bind("ALT + Scroll_Lock", "Punto: transliterate selection", "punto translit")
end

-- SUPER+SHIFT+A: disable Omarchy default (ChatGPT), Claude desktop app is used instead
hl.unbind("SUPER + SHIFT + A")
o.bind("SUPER + SHIFT + A", "Claude", { launch = "gtk-launch com.anthropic.Claude" })

-- F3 opens Gmail PWA; Fn+F3 (XF86Mail) sends real F3
o.bind("F3", "Gmail", { launch = "gtk-launch Gmail" })
hl.unbind("XF86Mail")
o.bind("XF86Mail", "Real F3", send_plain_key("F3"))

-- Screenshot with a shutter sound (polish-19)
hl.unbind("PRINT")
o.bind("PRINT", "Screenshot", polish .. "screenshot-feedback")

-- Move window to workspace as one gesture: the window lifts into a card in the middle
-- of the screen, the workspaces slide underneath it like Super+N, then it drops into
-- the new layout once the slide has settled.
-- Lift = float + pin at the same geometry (no_anim so it doesn't jump), then an animated
-- resize; drop = unpin + unfloat. While the app catches up, Hyprland scales its old
-- frame into the animated box, so the card keeps the window's own proportions: the
-- content zooms evenly instead of letters squashing into a barcode.
-- Pressing another number while still holding Super+Shift retargets the carried window
-- instead of starting over; stale timers are dropped by the generation check.
-- Card area, as a share of the monitor's usable area (minus the bar): 0.6 x 0.6.
local LIFT_AREA = 0.36
-- The window lifts first, then the workspace changes underneath it.
local LIFT_LEAD_MS = 120
-- Drop once springSpaces has settled (450ms left a visible jump).
local DROP_MS = 650
local lift = nil

local function drop(l)
  lift = nil
  local sel = "address:" .. l.addr
  hl.dispatch(hl.dsp.window.pin({ window = sel }))
  if l.was_floating then
    hl.dispatch(hl.dsp.window.resize({ x = l.width, y = l.height, window = sel }))
    hl.dispatch(hl.dsp.window.move({ x = l.x, y = l.y, window = sel }))
  else
    hl.dispatch(hl.dsp.window.float({ action = "disable", window = sel }))
  end
end

local function schedule(l, ms, fn)
  local gen = l.gen
  hl.timer(function()
    if lift == l and l.gen == gen then fn() end
  end, { timeout = ms, type = "oneshot" })
end

local function move_window_to(ws)
  return function()
    local w = hl.get_active_window()
    if lift and w and w.address == lift.addr then
      local l = lift
      l.gen = l.gen + 1
      hl.dispatch(hl.dsp.focus({ workspace = ws }))
      schedule(l, DROP_MS, function() drop(l) end)
      return
    end
    if lift then drop(lift) end
    local cur = hl.get_active_workspace()
    if not w or w.fullscreen ~= 0 or w.pinned or not w.workspace or w.workspace.id < 0
      or (cur and tostring(cur.id) == ws) then
      hl.dispatch(hl.dsp.window.move({ workspace = ws }))
      return
    end
    local sel = "address:" .. w.address
    local l = {
      addr = w.address, gen = 0, was_floating = w.floating,
      x = w.at.x, y = w.at.y, width = w.size.x, height = w.size.y,
    }
    hl.dispatch(hl.dsp.window.set_prop({ prop = "no_anim", value = "1", window = sel }))
    if not l.was_floating then
      hl.dispatch(hl.dsp.window.float({ action = "enable", window = sel }))
      hl.dispatch(hl.dsp.window.resize({ x = l.width, y = l.height, window = sel }))
      hl.dispatch(hl.dsp.window.move({ x = l.x, y = l.y, window = sel }))
    end
    hl.dispatch(hl.dsp.window.set_prop({ prop = "no_anim", value = "0", window = sel }))
    hl.dispatch(hl.dsp.window.pin({ window = sel }))
    lift = l
    local m = hl.get_active_monitor()
    local r = m.reserved
    local mw, mh = m.width / m.scale - r.left - r.right, m.height / m.scale - r.top - r.bottom
    -- Same area for every window, the window's aspect ratio, never past 90% of the screen.
    local k = math.min(math.sqrt(LIFT_AREA * mw * mh / (l.width * l.height)),
      0.9 * mw / l.width, 0.9 * mh / l.height)
    local cw, ch = math.floor(l.width * k), math.floor(l.height * k)
    hl.dispatch(hl.dsp.window.resize({ x = cw, y = ch, window = sel }))
    hl.dispatch(hl.dsp.window.move({
      x = math.floor(m.x + r.left + (mw - cw) / 2), y = math.floor(m.y + r.top + (mh - ch) / 2), window = sel,
    }))
    schedule(l, LIFT_LEAD_MS, function() hl.dispatch(hl.dsp.focus({ workspace = ws })) end)
    schedule(l, LIFT_LEAD_MS + DROP_MS, function() drop(l) end)
  end
end

for workspace = 1, 10 do
  local key = "SUPER + SHIFT + code:" .. tostring(workspace + 9)
  hl.unbind(key)
  o.bind(key, "Move window to workspace " .. workspace, move_window_to(tostring(workspace)))
end

-- Block every other keybinding (workspace switching etc.) while the slurp
-- picker is up, so the frozen screen can't hide a workspace change.
-- Replicates omarchy's picker binds, which live in the global submap.
local function define_capture_submap()
  hl.define_submap("capture", function()
    local pick = "omarchy-capture-region "
    hl.bind("RETURN", hl.dsp.exec_cmd(pick .. "--take-window"))
    hl.bind("CTRL + RETURN", hl.dsp.exec_cmd(pick .. "--take-fullscreen"))
    hl.bind("TAB", hl.dsp.exec_cmd(pick .. "--select-window next"))
    hl.bind("CTRL + TAB", hl.dsp.exec_cmd(pick .. "--select-window prev"))
    for _, d in ipairs({ "left", "right", "up", "down" }) do
      hl.bind(d:upper(), hl.dsp.exec_cmd(pick .. "--select-window " .. d))
    end
  end)
end

-- Stateless (counts live selection layers) so a missed event can't leave
-- the submap stuck; errors go to a log instead of Hyprland's error popup.
local function capture_log(err)
  local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/capture-submap.log", "a")
  if f then f:write(os.date("%T "), tostring(err), "\n") f:close() end
end

local function sync_capture_submap()
  local open = #hl.get_layers({ namespace = "selection" }) > 0
  local current = hl.get_current_submap()
  if open and current ~= "capture" then
    -- omarchy unbinds its picker keys on close, which also strips them from
    -- this submap, so it is rebuilt each time.
    define_capture_submap()
    hl.dispatch(hl.dsp.submap("capture"))
  elseif not open and current == "capture" then
    hl.dispatch(hl.dsp.submap("reset"))
  end
end

for _, event in ipairs({ "layer.opened", "layer.closed" }) do
  hl.on(event, function(layer)
    local ok, err = pcall(function()
      if layer.namespace ~= "selection" then return end
      -- Let the layer list settle before counting.
      hl.timer(function()
        local ok2, err2 = pcall(sync_capture_submap)
        if not ok2 then capture_log(err2) end
      end, { timeout = 20, type = "oneshot" })
    end)
    if not ok then capture_log(err) end
  end)
end

-- Super+Space over Super+K opens the menu instead of only closing Super+K (polish-35).
hl.unbind("SUPER + SPACE")
o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu-space")

