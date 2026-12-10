-- Omaglass app group "clipboard" (install.sh --apps): loaded by ~/.config/hypr/apps.lua.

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
