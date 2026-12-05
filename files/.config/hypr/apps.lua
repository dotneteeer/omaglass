-- App keybindings and fixes that stay in both firewatch modes (`firewatch off` keeps this file
-- and requires it from Omarchy's stock bindings.lua). Loaded by bindings.lua.

local function send_plain_key(key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

-- Universal clipboard (Omarchy clipboard.lua) by keycode: key names like "V" are looked
-- up in the active layout and fail with "key not found" when RU is active.
local function send_chord(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

local function is_terminal()
  local w = hl.get_active_window()
  for _, tag in ipairs(w and w.tags or {}) do
    if tag:gsub("%*$", "") == "terminal" then return true end
  end
  return false
end

local function clip(code, term_aware)
  return function()
    send_chord((term_aware and is_terminal()) and "CTRL SHIFT" or "CTRL", code)
  end
end

for _, k in ipairs({ "A", "C", "V", "X" }) do hl.unbind("SUPER + " .. k) end
o.bind("SUPER + A", "Select all", clip("code:38"))
o.bind("SUPER + C", "Universal copy", clip("code:54", true))
o.bind("SUPER + V", "Universal paste", clip("code:55", true))
o.bind("SUPER + X", "Universal cut", clip("code:53"))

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

-- Nautilus is the file manager (Omarchy 4.6 hardcodes Folio in omarchy-launch-files*).
hl.unbind("SUPER + SHIFT + F")
hl.unbind("SUPER + ALT + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager", "uwsm-app -- nautilus --new-window")
o.bind("SUPER + ALT + SHIFT + F", "File manager (cwd)", 'uwsm-app -- nautilus --new-window "$(omarchy-cmd-terminal-cwd)"')
