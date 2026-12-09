-- Personal input overrides (Omarchy's examples: $OMARCHY_PATH/config/hypr/input.lua).

-- US + Russian layouts, switch with Alt+Shift.
hl.config({
  input = {
    kb_layout = "us,ru",
    kb_options = "grp:alt_shift_toggle",
  },
})

-- This keyboard: F10/F11/F12 are mute / volume down / volume up, and Fn+F10/F11/F12
-- (sent as XF86Audio*) give real F10/F11/F12 to the focused window.
local polish = os.getenv("HOME") .. "/.config/omarchy/polish-bin/"
o.bind("F10", "Mute", polish .. "volume-feedback mute-toggle", { locked = true })
o.bind("F11", "Volume down", polish .. "volume-feedback -2", { locked = true, repeating = true })
o.bind("F12", "Volume up", polish .. "volume-feedback +2", { locked = true, repeating = true })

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
