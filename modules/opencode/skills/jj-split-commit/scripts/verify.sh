#!/usr/bin/env bash
# Check the split and show what's left to distribute.
#
# Usage: verify.sh [-q]
#
# Exit codes:
#   0  complete: the parts together reproduce the source exactly
#   1  broken: originals rewritten, conflicts, parts conflicting with each other,
#      or parts outside the tree on the base
#   2  incomplete: some of the change is not in any part yet (or a part is empty)
#
# "Together" means: all parts' heads merged. Siblings must not overlap in a way
# that conflicts, and the merged result must equal the source.
source "$(dirname "$0")/lib.sh"
require_state

QUIET=0; [[ "${1:-}" == "-q" ]] && QUIET=1
say() { [[ $QUIET -eq 1 ]] || echo "$@"; }
broken=0 incomplete=0

while IFS=$'\t' read -r ch commit d; do
  now=$(commit_of "$ch")
  if [[ "$now" != "$commit" ]]; then
    echo "FAIL: original $(short "$ch") ($d) was rewritten. Undo with 'jj undo' or 'jj op restore $(cat "$STATE/op")'."
    broken=1
  fi
done <"$STATE/originals.tsv"

ORIG_SET=$(cut -f1 "$STATE/originals.tsv" | paste -sd'|' -)
if [[ -n "$(j log -r "@ & ($ORIG_SET)" --no-graph -T '"x"')" ]]; then
  echo "WARNING: @ is an original commit; any file edit rewrites it. Run: jj edit <part>  (or jj new <part>)"
fi

PARTS=$(visible_parts)
if [[ -z "$PARTS" ]]; then
  say "No parts yet. Write a plan and run scaffold.sh."
  exit 2
fi
PREV=$(parts_revset)

say "part             change        parent          bookmark             size        title"
while IFS=$'\t' read -r id ch; do
  pch=$(change_of "$ch-")
  if [[ "$pch" == "$BASE" ]]; then parent=base
  else parent=$(awk -F'\t' -v c="$pch" '$2 == c { print $1 }' "$STATE/parts.tsv"); fi
  if [[ -z "$parent" ]]; then
    echo "FAIL: part '$id' sits on $(short "$pch"), which is neither the base nor a part"
    broken=1; parent="?"
  fi
  bm=$(awk -F'\t' -v id="$id" '$1 == id { print $3 }' "$STATE/plan.tsv" 2>/dev/null)
  if [[ "$(j log -r "$ch" --no-graph -T 'if(conflict, "c", "")')" == c ]]; then
    size=CONFLICT; broken=1
  elif [[ "$(j log -r "$ch" --no-graph -T 'if(empty, "e", "")')" == e ]]; then
    size=EMPTY; incomplete=1
  else
    size=$(j diff -r "$ch" --git | awk '/^@@/{b=1;next} /^diff --git/{b=0} b&&/^\+/{a++} b&&/^-/{d++} END{printf "+%d -%d", a, d}')
  fi
  say "$(printf '%-16s %-13s %-15s %-20s %-11s %s' "$id" "$(short "$ch")" "$parent" "${bm:--}" "$size" "$(desc_of "$ch")")"
done <<<"$PARTS"

stray=$(j log -r "($BASE..heads($PREV)) ~ ($PREV)" --no-graph -T 'change_id.short() ++ " " ++ description.first_line() ++ "\n"')
if [[ -n "$stray" ]]; then
  echo "FAIL: commits between the base and the parts that are not parts:"
  echo "$stray" | sed 's/^/  /'
  broken=1
fi

HEADS=($(changes_in "heads($PREV)"))
TMPM=""
if [[ ${#HEADS[@]} -eq 1 ]]; then
  COMBINED=${HEADS[0]}
else
  out=$(j new --no-edit "${HEADS[@]}" -m "split-commit verify (temporary)" 2>&1)
  TMPM=$(change_of "$(awk '/^Created new commit/ { print $4; exit }' <<<"$out")")
  [[ -n "$TMPM" ]] || die "could not create the temporary merge: $out"
  trap 'j abandon "$TMPM" >/dev/null 2>&1 || true' EXIT
  COMBINED=$TMPM
  if [[ "$(j log -r "$TMPM" --no-graph -T 'if(conflict, "c", "")')" == c ]]; then
    echo "FAIL: sibling parts conflict with each other when merged:"
    j resolve --list -r "$TMPM" 2>/dev/null | sed 's/^/  /'
    echo "  Make one of them depend on the other, or move the overlapping hunks into one part."
    broken=1
  fi
fi

remaining=$(j diff --from "$COMBINED" --to "$SOURCE" --summary)
if [[ -n "$remaining" ]]; then
  incomplete=1
  say ""
  say "Not yet in any part (diff from all parts combined to the source):"
  say "$(sed 's/^/  /' <<<"$remaining")"
  say "  To distribute: jj edit <part>, then hunks.sh list <path> / jj restore --from $(short "$SOURCE") <path>"
fi

if [[ $broken -eq 1 ]]; then exit 1; fi
if [[ $incomplete -eq 1 ]]; then say ""; say "INCOMPLETE"; exit 2; fi
say ""
say "OK: originals untouched, no conflicts, parts combined == source"
