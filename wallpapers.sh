#!/bin/bash
# Download the Omaglass wallpapers listed in ./wallpapers.list (Apple's and artists' pictures stay out
# of the repo) into ~/.config/omarchy/backgrounds/omaglass{,-night}/, where Omarchy's background menu
# (omarchy background) lists them for that theme. Each family gets the same file name in both
# themes; dynamic families keep their frames in ~/.local/share/omaglass/dynamic/<family>/.
#
#   ./wallpapers.sh           the main set
#   ./wallpapers.sh --extra   the main set and the extra one
# Pictures are stored as JPEG (quality 95, full chroma) at most 3840 px on the long side (the 6K PNGs
# decode slowly). Safe to re-run: an existing file is kept (delete it to fetch it again).
set -euo pipefail

HERE=$(dirname "$(readlink -f "$0")")
BG=~/.config/omarchy/backgrounds
DYN=~/.local/share/omaglass/dynamic
sets='^main$'
[[ ${1:-} == --extra ]] && sets='^(main|extra)$'
command -v magick >/dev/null || { echo "Needs ImageMagick (magick)." >&2; exit 1; }
command -v heif-dec >/dev/null || { echo "Needs libheif (heif-dec)." >&2; exit 1; }
mkdir -p "$BG/omaglass" "$BG/omaglass-night" "$DYN"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Optional fixes after the url, as #flag[,flag]: denoise (grainy source), lift / dim (the strip
# under the bar: lift raises dark tones so dark text reads, dim lowers bright ones for white text;
# such a picture is cropped to the 16:9 screen first, so the strip is where the bar is).
# frame=N takes picture N of a multi-picture HEIC (a macOS dynamic desktop), as heif-dec numbers them.
fetch() {  # url[#flags] dest.jpg
  [[ -s $2 ]] && return
  local url=${1%%#*} flags=,${1#*#}, src=$tmp/src
  [[ $1 == *#* ]] || flags=,
  local name=${url##*/}; name=${name%%\?*}
  echo "  $(printf '%b' "${name//%/\\x}")${flags//,/ }"
  if [[ $flags =~ ,frame=([0-9]+), ]]; then
    # One download and decode per HEIC, shared by its frames.
    local dir; dir=$tmp/$(md5sum <<< "$url" | cut -c1-16)
    if [[ ! -d $dir ]]; then
      mkdir "$dir"
      curl -fsSL --compressed -A 'Mozilla/5.0' --retry 2 -o "$dir/src.heic" "$url" &&
        heif-dec --disable-limits --quiet -q 100 "$dir/src.heic" -o "$dir/f.jpg" ||
        { echo "  !! download or decode failed: $url" >&2; return; }
      rm "$dir/src.heic"
    fi
    src=$dir/f-${BASH_REMATCH[1]}.jpg
    [[ -s $src ]] || { echo "  !! no frame ${BASH_REMATCH[1]} in $url" >&2; return; }
  else
    curl -fsSL -A 'Mozilla/5.0' --retry 2 -o "$src" "$url" || { echo "  !! download failed: $url" >&2; return; }
  fi
  local fix=()
  [[ $flags == *,denoise,* ]] && fix+=(-wavelet-denoise 6%)
  if [[ $flags == *,lift,* || $flags == *,dim,* ]]; then
    # Full strength over the bar (36 px of 1080), fading out by 100 px.
    # On Lab lightness only, so hues stay; aims a little past 7:1 for dark text (L* 68) and white (L* 36).
    local curve='u<0.68 ? 0.68-(0.68-u)*0.12 : u'
    [[ $flags == *,dim,* ]] && curve='u>0.36 ? 0.36+(u-0.36)*0.12 : u'
    fix+=(-resize 3840x2160^ -gravity center -extent 3840x2160 +repage
      \( +clone -colorspace Lab -channel R -fx "$curve" +channel -colorspace sRGB \)
      \( -size 3840x72 xc:white \( -size 3840x128 gradient:white-black \) -append -size 3840x1960 xc:black -append \)
      -compose over -composite)
  fi
  magick "$src[0]" "${fix[@]}" -resize '3840x3840>' -quality 95 -sampling-factor 4:4:4 "$tmp/out.jpg" && mv "$tmp/out.jpg" "$2"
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
    [[ ${urls[0]} == - ]] || fetch "${urls[0]}" "$BG/omaglass/$fam.jpg"
    [[ ${urls[1]} == - ]] || fetch "${urls[1]}" "$BG/omaglass-night/$fam.jpg"
  fi
done < <(grep -v '^#' "$HERE/wallpapers.list")
du -sh "$BG/omaglass" "$BG/omaglass-night" "$DYN" | sed 's/^/  /'
