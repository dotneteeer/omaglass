#!/bin/bash
# Download the Omaglass wallpapers listed in ./wallpapers.list (Apple's and artists' pictures stay out
# of the repo) into ~/.config/omarchy/backgrounds/omaglass{,-night}/, where Omarchy's background menu
# (omarchy background) lists them for that theme. Each family gets the same file name in both
# themes; dynamic families keep their frames in ~/.local/share/omaglass/dynamic/<family>/.
#
#   ./wallpapers.sh           the main set
#   ./wallpapers.sh --extra   the main set and the extra one
# Pictures are stored as JPEG at most 3840 px on the long side (the 6K PNGs decode slowly). Safe to re-run.
set -euo pipefail

HERE=$(dirname "$(readlink -f "$0")")
BG=~/.config/omarchy/backgrounds
DYN=~/.local/share/omaglass/dynamic
sets='^main$'
[[ ${1:-} == --extra ]] && sets='^(main|extra)$'
command -v magick >/dev/null || { echo "Needs ImageMagick (magick)." >&2; exit 1; }
mkdir -p "$BG/omaglass" "$BG/omaglass-night" "$DYN"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fetch() {  # url dest.jpg
  [[ -s $2 ]] && return
  echo "  ${1##*/}"
  if curl -fsSL -A 'Mozilla/5.0' --retry 2 -o "$tmp/src" "$1"; then
    magick "$tmp/src" -resize '3840x3840>' -quality 90 "$tmp/out.jpg" && mv "$tmp/out.jpg" "$2"
  else
    echo "  !! download failed: $1" >&2
  fi
}

while read -r set fam rest; do
  [[ $set =~ $sets ]] || continue
  echo "$fam"
  read -ra urls <<< "$rest"
  if [[ ${urls[0]} == dynamic ]]; then
    mkdir -p "$DYN/$fam"
    for i in 1 2 3 4; do
      fetch "${urls[$i]}" "$DYN/$fam/$(sed -n "${i}p" <<< $'dawn\nday\ndusk\nnight').jpg"
    done
    # In the menu: the day frame under the light theme, the night frame under the dark one.
    ln -sfn "$DYN/$fam/day.jpg" "$BG/omaglass/$fam.jpg"
    ln -sfn "$DYN/$fam/night.jpg" "$BG/omaglass-night/$fam.jpg"
  else
    fetch "${urls[0]}" "$BG/omaglass/$fam.jpg"
    fetch "${urls[1]}" "$BG/omaglass-night/$fam.jpg"
  fi
done < <(grep -v '^#' "$HERE/wallpapers.list")
du -sh "$BG/omaglass" "$BG/omaglass-night" "$DYN" | sed 's/^/  /'
