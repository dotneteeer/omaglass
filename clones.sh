#!/bin/bash
# Keep the shell clones (~/.config/omarchy/plugins/user.*) on top of Omarchy's stock plugins.
# bases/ holds the stock files each clone was last merged onto (bases/VERSION says which Omarchy).
#
#   clones.sh status [stock-root]   clone files whose stock counterpart changed since the base,
#                                   new stock files the clones lack, stock files that disappeared
#   clones.sh merge  [stock-root]   3-way merge (base -> stock) into every such clone file;
#                                   conflicts are left marked <<<<<<< in the clone and listed
#   clones.sh rebase                after merging and testing: bases/ := current stock
#   clones.sh map    [stock-root]   clone file <TAB> stock file
# stock-root defaults to $OMARCHY_PATH/shell/plugins; for a pre-flight check pass an unpacked
# new package's usr/share/omarchy/shell/plugins (see UPDATE.md).
set -euo pipefail
HERE=$(dirname "$(readlink -f "$0")")
P=~/.config/omarchy/plugins
BASES=$HERE/bases
cmd=${1:-status}
R=${2:-${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins}

# Whole-plugin clones: user.<name> <-> <name>; bar-widget clones: one file set inside bar/widgets.
WHOLE=(bar menu dock agents clipboard notifications osd)
declare -A WIDGET=([tray]=Tray [workspaces]=Workspaces [active-window]=ActiveWindow [keyboard-layout]=KeyboardLayout)
declare -A PANEL=([weather]=panels/weather)

map() {  # clone-relative path <TAB> stock-relative path
  local n f b
  for n in "${WHOLE[@]}"; do
    [[ -d $P/user.$n ]] || continue
    (cd "$P/user.$n" && find . -type f ! -name '*.bak*' | sed 's|^\./||') | while read -r f; do
      printf 'user.%s/%s\t%s/%s\n' "$n" "$f" "$n" "$f"; done
  done
  for n in "${!WIDGET[@]}"; do
    [[ -d $P/user.$n ]] || continue
    for f in "$P/user.$n"/*; do
      b=${f##*/}
      [[ $b == manifest.json ]] && b=${WIDGET[$n]}.manifest.json
      printf 'user.%s/%s\tbar/widgets/%s\n' "$n" "${f##*/}" "$b"
    done
  done
  for n in "${!PANEL[@]}"; do
    [[ -d $P/user.$n ]] || continue
    for f in "$P/user.$n"/*; do printf 'user.%s/%s\t%s/%s\n' "$n" "${f##*/}" "${PANEL[$n]}" "${f##*/}"; done
  done
}

# The stock file as Omarchy ships it: stock-ui/apply patches some stock files in place and keeps
# the original beside them as <file>.omaglass-stock; compare and merge against that one.
pristine() { [[ -f $1.omaglass-stock ]] && echo "$1.omaglass-stock" || echo "$1"; }

# New stock files inside a whole-plugin clone's source that the clone doesn't have yet.
missing() {
  local n f
  for n in "${WHOLE[@]}"; do
    [[ -d $P/user.$n && -d $R/$n ]] || continue
    (cd "$R/$n" && find . -type f ! -name '*.omaglass-stock' | sed 's|^\./||') | while read -r f; do
      [[ -e $P/user.$n/$f ]] || grep -qxF "$f" "$BASES/user.$n.stock-files" 2>/dev/null || echo "user.$n/$f"; done
  done
}

case $cmd in
  map) map ;;
  status|merge)
    [[ -f $BASES/VERSION ]] || { echo "No bases/: run '$0 rebase' on the version the clones match." >&2; exit 1; }
    echo "bases: Omarchy $(cat "$BASES/VERSION"); stock: $R"
    changed=0 conflicts=0
    while IFS=$'\t' read -r c s; do
      base=$BASES/$c new=$R/$s live=$P/$c
      [[ -f $base ]] || continue  # ours only (no stock counterpart)
      if [[ ! -f $new ]]; then echo "GONE      $c  (stock $s removed: check what replaced it)"; changed=1; continue; fi
      new=$(pristine "$new")
      cmp -s "$base" "$new" && continue
      changed=1
      if [[ $cmd == status ]]; then echo "UPSTREAM  $c  (+$(diff "$base" "$new" | grep -c '^[<>]') lines)"; continue; fi
      if git merge-file -L clone -L base -L stock "$live" "$base" "$new"; then echo "MERGED    $c"
      else echo "CONFLICT  $c"; conflicts=1; fi
    done < <(map)
    while read -r f; do [[ -n $f ]] && { echo "NEW       $f  (copy from stock if the clone needs it)"; changed=1; }; done < <(missing)
    ((changed)) || echo "all clones match their stock base"
    if [[ $cmd == merge ]]; then
      ((conflicts)) && echo "Resolve the <<<<<<< blocks, restart the shell, test, then: $0 rebase"
      ((conflicts)) || { ((changed)) && echo "Restart the shell, test, then: $0 rebase"; }
    fi
    ;;
  rebase)
    rm -rf "$BASES"; mkdir -p "$BASES"
    while IFS=$'\t' read -r c s; do
      [[ -f $R/$s ]] && install -Dm644 "$(pristine "$R/$s")" "$BASES/$c"
    done < <(map)
    for n in "${WHOLE[@]}"; do  # what stock had, so later only really new files are reported
      [[ -d $P/user.$n && -d $R/$n ]] && (cd "$R/$n" && find . -type f ! -name '*.omaglass-stock' | sed 's|^\./||' | sort) > "$BASES/user.$n.stock-files"
    done
    omarchy version 2>/dev/null > "$BASES/VERSION"
    echo "bases/ := stock of Omarchy $(cat "$BASES/VERSION") ($(find "$BASES" -type f ! -name "*.stock-files" ! -name VERSION | wc -l) files)"
    ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
