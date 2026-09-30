#!/usr/bin/env bash
# Check the consolidation invariants and print the per-commit status.
#
# Usage: verify.sh [-q]
#   -q  only print failures
#
# Fails (exit 1) if:
#   - any original commit was rewritten,
#   - the copy contains conflicts,
#   - the copy's top tree differs from the original top tree.
# Per commit it also reports whether the copy's tree still equals the original's.
# Changes only ever move down the stack, so every commit at or above the highest
# source commit must stay "same"; "differs" is expected only below it.
source "$(dirname "$0")/lib.sh"
require_state

QUIET=0
[[ "${1:-}" == "-q" ]] && QUIET=1
fail=0
say() { [[ $QUIET -eq 1 ]] || echo "$@"; }

visible=$(dup_visible)
[[ -n "$(change_of "$TMP_BOOKMARK")" ]] || { echo "FAIL: bookmark $TMP_BOOKMARK is missing (was it deleted by a plain 'jj abandon'?)"; exit 1; }

say "original      copy          tree     description"
while IFS=$'\t' read -r oc ocommit dc desc; do
  now=$(commit_of "$oc")
  if [[ "$now" != "$ocommit" ]]; then
    echo "FAIL: original $(short "$oc") was rewritten ($(short "$ocommit") -> $(short "$now")). Undo with 'jj undo' or 'jj op restore $(cat "$STATE/op")'."
    fail=1
  fi
  if grep -qx "$dc" <<<"$visible"; then
    if same_tree "$oc" "$dc"; then status=same; else status=differs; fi
    say "$(short "$oc")  $(short "$dc")  $(printf '%-7s' "$status")  $desc"
  else
    say "$(short "$oc")  (abandoned)   -        $desc"
  fi
done <"$STATE/map.tsv"

extra=$(j log -r "($BASE)..$TMP_BOOKMARK" --no-graph -T 'change_id ++ "\n"' | grep -vxF -f <(cut -f3 "$STATE/map.tsv") || true)
[[ -z "$extra" ]] || say "note: the copy has commits that are not duplicates: $(tr '\n' ' ' <<<"$extra")"

conflicts=$(j log -r "($BASE)..$TMP_BOOKMARK & conflicts()" --no-graph -T 'change_id.short() ++ " " ++ description.first_line() ++ "\n"')
if [[ -n "$conflicts" ]]; then
  echo "FAIL: conflicts in the copy:"
  echo "$conflicts" | sed 's/^/  /'
  fail=1
fi

if ! same_tree "$ORIG_TOP" "$TMP_BOOKMARK"; then
  echo "FAIL: copy top differs from original top:"
  j diff --from "$ORIG_TOP" --to "$TMP_BOOKMARK" --summary | sed 's/^/  /'
  fail=1
fi

if [[ -n "$(j log -r "@ & descendants(($BASE)..$ORIG_TOP)" --no-graph -T '"x"')" ]]; then
  say "warning: @ is on the original stack; edits would be snapshotted into it. Run: jj new $TMP_BOOKMARK"
fi

if [[ $fail -eq 0 ]]; then say "OK: original untouched, no conflicts, copy top == original top"; fi
exit $fail
