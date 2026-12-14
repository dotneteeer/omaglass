#!/bin/bash
# Reference material from a real Mac, gathered in one visit (the Mac is borrowed, so get it all at once).
# Run from Linux:  ref/macos-harvest.sh <ssh-host>     → ~/Work/omaglass-macos-ref/<macOS version>/
# The Mac needs (once, ~5 min): System Settings → General → Sharing → Remote Login on, this machine's
# ~/.ssh/id_ed25519.pub in the Mac's ~/.ssh/authorized_keys, and in Privacy & Security both
# "Screen & System Audio Recording" and "Accessibility" allowed for sshd-keygen-wrapper (for shots).
# Apple's assets are for personal reference: never commit them to the repo.
set -euo pipefail
host=${1:?usage: macos-harvest.sh <ssh-host>}
ver=$(ssh "$host" sw_vers -productVersion)
out=~/Work/omaglass-macos-ref/$ver
mkdir -p "$out"

ssh "$host" 'bash -s' <<'MAC'
set -u
o=~/omaglass-ref; rm -rf "$o"; mkdir -p "$o"/{defaults,assets,shots}
sw_vers > "$o/sw_vers.txt"
system_profiler SPHardwareDataType SPDisplaysDataType > "$o/hardware.txt" 2>/dev/null
# Settings behind what we restyle: dock (magnification, recents, minimize effect), appearance,
# accent, Liquid Glass, menu bar clock, Finder, notifications, accessibility (reduce transparency).
for d in com.apple.dock NSGlobalDomain com.apple.finder com.apple.controlcenter com.apple.WindowManager \
         com.apple.menuextra.clock com.apple.notificationcenterui com.apple.universalaccess com.apple.Spotlight; do
  defaults read "$d" > "$o/defaults/$d.txt" 2>&1
done
# Small assets: system sounds, wallpaper list with sizes (big HEICs are fetched one by one later).
cp -R /System/Library/Sounds "$o/assets/" 2>/dev/null
ls -laR "/System/Library/Desktop Pictures" > "$o/assets/desktop-pictures.txt" 2>/dev/null
ls /Applications /System/Applications /System/Applications/Utilities > "$o/assets/apps.txt" 2>/dev/null
# Still shots of the desktop as it is, light and dark (appearance switched via System Events).
shot() { screencapture -x -t png "$o/shots/$1.png"; }
for mode in false true; do
  osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $mode"
  sleep 2; shot "desktop-dark-$mode"
done
tar -C ~ -czf ~/omaglass-ref.tgz omaglass-ref
MAC

scp -q "$host:omaglass-ref.tgz" "$out/"
tar -C "$out" -xzf "$out/omaglass-ref.tgz" --strip-components=1 && rm "$out/omaglass-ref.tgz"
echo "→ $out"
# Menus, panels, notifications and animations are shot live in the session (screencapture, and
# screencapture -v for 60 fps clips of the dock, menus and panels opening), one by one with a look each.
