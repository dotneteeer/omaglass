-- Omaglass app group "chrome" (install.sh --apps): loaded by ~/.config/hypr/apps.lua.

-- Warm page cache so the first browser launch after login isn't slow.
-- Reads the Chrome binary once at low CPU/IO priority, then exits.
-- Measured: first window ~2.0s cold -> ~1.1s with this (~0.8s fully warm).
-- Deliberately skips the profile and /opt/google/chrome resources: ~0.1s gain
-- each, not worth reading up to 1.2GB on every login.
o.exec_on_start("nice -n 19 ionice -c3 cat /opt/google/chrome/chrome > /dev/null 2>&1")
