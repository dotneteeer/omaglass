#!/bin/bash
# The weather widget gives up ~10s after shell start, but eno1 needs ~19s to come up,
# so it stays empty until its 15-minute timer. Once online, force a silent refetch:
# the panel refreshes whenever weather.json's coordinates change, so nudge longitude
# by 1e-5 (~1 m) and restore it. (Opening the panel worked too but flashed it on screen.)
(
  f=~/.local/state/omarchy/settings/weather.json
  [ -f "$f" ] || exit 0
  nm-online -q -t 120 || exit 0
  for _ in {1..30}; do omarchy-shell shell ping >/dev/null 2>&1 && break; sleep 1; done
  sleep 2
  orig=$(cat "$f")
  jq '.longitude += 0.00001' <<<"$orig" > "$f"
  sleep 15
  printf '%s\n' "$orig" > "$f"
) >/dev/null 2>&1 &
