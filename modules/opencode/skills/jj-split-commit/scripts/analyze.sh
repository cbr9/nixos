#!/usr/bin/env bash
# Summarise the change being split: original commits and messages, bookmarks,
# and per-file status, size and number of hunks.
#
# Usage: analyze.sh
source "$(dirname "$0")/lib.sh"
require_state

echo "== Original commits (bottom-up)"
while IFS=$'\t' read -r ch _ d; do echo "  $(short "$ch")  $d"; done <"$STATE/originals.tsv"
if [[ -s "$STATE/bookmarks.tsv" ]]; then
  echo "== Bookmarks on the originals"
  while IFS=$'\t' read -r b ch; do echo "  $b -> $(short "$ch")"; done <"$STATE/bookmarks.tsv"
fi
echo "   (full messages: $STATE/messages.txt)"
echo

echo "== Files (status, +added -removed, hunks)"
j diff --from "$BASE" --to "$SOURCE" --summary | while read -r st path; do
  case "$st" in
    R|C) p=$(sed -E 's/.*=> ?//; s/[{}]//g' <<<"$path") ;;
    *) p=$path ;;
  esac
  counts=$(j diff --from "$BASE" --to "$SOURCE" --git "$(fs "$p")" | awk '
    /^@@/ { body = 1; next }
    /^diff --git/ { body = 0 }
    body && /^\+/ { a++ } body && /^-/ { d++ }
    END { printf "+%d -%d", a, d }')
  hunks=$("$(dirname "$0")/hunks.sh" count "$p" --from "$BASE")
  printf '  %s  %-50s %-12s %s hunk(s)\n' "$st" "$path" "$counts" "$hunks"
done
echo
j diff --from "$BASE" --to "$SOURCE" --stat | tail -n1 | sed 's/^/  /'
