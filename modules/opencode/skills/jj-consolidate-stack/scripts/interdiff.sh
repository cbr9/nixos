#!/usr/bin/env bash
# Show, for every commit, how the copy's change differs from the original's change
# (jj interdiff). Empty output for a commit means its change is untouched.
#
# Usage: interdiff.sh [jj diff format args / paths...]   e.g. --stat, --summary, --git, src/foo.py
source "$(dirname "$0")/lib.sh"
require_state

visible=$(dup_visible)
while IFS=$'\t' read -r oc _ dc desc; do
  echo "=== $(short "$oc") -> $(short "$dc")  $desc"
  if ! grep -qx "$dc" <<<"$visible"; then
    echo "(abandoned in the copy; the original's change was:)"
    j diff -r "$oc" --stat
    continue
  fi
  out=$(j interdiff --from "$oc" --to "$dc" "$@")
  if [[ -z "$out" ]]; then echo "(unchanged)"; else echo "$out"; fi
done <"$STATE/map.tsv"
