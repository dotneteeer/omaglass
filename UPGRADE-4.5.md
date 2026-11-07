# Upgrade to Omarchy 4.5 — decisions (2026-11-07)

Goal: move back to stock Omarchy wherever the visual difference is small; keep what 4.5 has no equivalent for.

## Take the 4.5 default
- Screenshots: Omasnap (drop user.shot-preview, polish-bin/screenshot-feedback PRINT bind). Tensaku not reinstalled.
- Input: Shift tap, Caps/compose changes as shipped (Alt+Shift us/ru stays via our input.lua).
- Dictation: Alt+Space toggle, hold Right Alt push-to-talk.
- Bar: Elsewhen OFF; keyboard-layout on the right as 4.5 puts it — fix its gap to the tray if still there.
- New hotkeys (Super+Q/A/M/~, …) accepted.
- Windows: Appearance > Window Transparency = Glassy; drop our window blur params from looknfeel.lua. hyprglass on shell layers stays.
- Autostart: as shipped (owed, herdr server). Claude Desktop opening full-screen after login → fix in place.
- Shell clones → stock: user.clock, user.tray (be ready to restore glyph icons), user.notifications, user.active-window, user.workspaces, user.shot-preview, user.lock (+ drop hooks/post-update.d/sync-user-lock.sh).

## Keep ours
- user.menu (Spotlight file search + preview) — port onto 4.5 menu.
- user.osd — keep, but show the user 4.5's OSD to compare.
- Firewatch themes, auto-appearance, SF fonts, MacTahoe icons, macOS cursor, Ocean sounds, hyprglass,
  Punto, Calculator F4, Gmail F3, Claude Super+Shift+A, Loupe/Papers/Text Editor/File Roller defaults,
  Telegram fix, portal fastpreview, memory protection, printing, volume-feedback (F10–F12).

## After the upgrade, revisit
- Springs animations + squircle corners vs 4.5 Appearance (Window Corners / Animations) — remind the user.
- omarchy-popover-dismiss daemon: check whether 4.5 panels make it unnecessary.

## Rollback
Root: Limine → snapshot "pre-4.5 manual" → `sudo limine-snapper-restore`.
Home: read-only btrfs snapshot `@home-pre-4.5` (top-level subvolume).

## Post-upgrade fixes (2026-11-07, after first reboot on 4.5)
- Back to our clones, merged onto 4.5: user.workspaces (spring capsule, numbers instead of the
  layout glyph), user.active-window (app name), user.tray (glyph icons).
- New minimal clones (patch only, re-merge after updates):
  user.agents — percentage next to the reset time (Panel.qml CompactLimit);
  user.notifications — bottom corner action buttons follow the card rounding (DeedButton/Toast).
- Bar: indicators in centerBegin (stock place; centered they grew both ways and jumped under the
  pointer), keyboard layout right of the tray (macOS order), weather + system-update in centerEnd.
- Tooltips near-opaque (glass-tokens.sh): 4.5 draws panel tooltips over the panel's own text.
- OSD: Hyprland layer fade restored for omarchy-osd (4.5 sets no_anim; our clone relies on it).
- Claude Desktop autostart waits for the tray (systemd drop-in app-claude@autostart.service.d):
  claude-desktop-extra 4.23 shows its window when no StatusNotifierWatcher exists at launch.
- Workspace default layout file (scrolling) removed → stock dwindle. It is written only by
  Appearance > Workspace Layout; not by the update.
- user.keyboard-layout: tooltip shows only the language (no "· Super + I").
- hyprglass card glass also on reminders, clipboard, emojis, image picker, polkit, network QR.
- Bar glass mask_threshold 0.18 + no feather: the white fringe around pale indicator icons mostly gone; bar panels (bg alpha 0.2) keep the glass.
- DON'T clone omarchy.indicators: 4.5 gives bar-widget clones no first-party services (idle, nightlight, notifications), so a cloned indicator can't toggle anything.
- user.osd: on hide only the contents fade (hud opacity no longer follows shown); the glass card then leaves whole — hyprglass dropped the glass the moment the card alpha passed its mask threshold.
- user.notifications: front card keeps its action buttons while the deck opens under the pointer (stock re-faded them on hover in/out).
- Tried 4.5 Rounded corners (6px) + default animations: user kept ours (mac_corners / mac_motion flags in looknfeel.lua).
- 4.5 app grid (Super+Alt+Space, layer omarchy-dock-apps) and dock (omarchy-dock): card glass + blur — the plain 0.2 wash melted into light wallpapers.
- user.notifications: a sent picture (screenshot) keeps its aspect (up to 16:9 at 40px high), decoded at 2× with mipmaps, 8px anti-aliased corners — the stock 40px centre crop with the 18px card radius looked blurry and blob-like.
- QML edits to a user plugin need `omarchy restart shell`; the hot reload kept the old component.

## Floating layout fixes (2026-11-07)
- hyprglass: "Unknown default_preset 'liquid'" on load — PLUGIN_INIT validated before the Lua presets
  existed; validateConfig() now runs only on the reload that follows (local patch, full diff in
  ~/.config/omarchy-macos-backup/hyprglass-local.patch; active after next login).
- user.dock (clone of omarchy.dock): clones get no appLibrary/shellConfig → local AppLibrary + dock
  section read from shell.json; icons via polish-bin/icon-index (polish-tiles Files icon); context
  menus opaque (hyprglass shows a 0.94 fill as ~60%, so 1.0); "all apps" button drawn as a light tile.
- Dock layer (omarchy-dock) has no glass/blur any more: it has no plate, so contour glass turned each
  icon (and the 3×3 squares) into tiny lenses. App grid (omarchy-dock-apps) keeps the card glass.
- Titlebars: button_rounding = -1 (round hover) at the end of hypr/hyprland.lua.
- user.notifications: round hover plate behind the ✕.
- user.active-window: no app name in the bar while the focused window has a titlebar (tag
  omarchy-floating-workspace, read from the Hyprland toplevel matched by its Wayland handle —
  Hyprland.activeToplevel stays null). Refreshed on focus/float/move/workspace events.
- Titlebar names come from .desktop Name/StartupWMClass (omarchy-hyprland-titlebars), so
  ~/.local/share/applications/org.omarchy.agent.desktop (NoDisplay) names the agent "Claude Code".
