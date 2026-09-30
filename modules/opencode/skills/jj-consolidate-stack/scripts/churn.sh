#!/usr/bin/env bash
# Find churn in a stack: files touched by several commits, lines added by a commit
# that don't survive to the top, and an overall churn number.
#
# Usage:
#   churn.sh                 with a consolidation in progress: analyse the copy,
#                            and print the churn number of the original vs the copy
#   churn.sh --orig          with a consolidation in progress: analyse the original
#   churn.sh <top> [base]    analyse base..top (base defaults to trunk())
#
# churn = sum over commits of (added + removed lines) - (added + removed lines of
# the stack's net diff). 0 means no commit undoes work of another.
source "$(dirname "$0")/lib.sh"

# Prints "file<TAB>adds<TAB>dels" for each file changed by the diff args.
diff_counts() {
  j diff --git "$@" | awk '
    /^diff --git / { hdr = 1; minus = ""; file = ""; next }
    hdr && /^--- / { minus = substr($0, 5); sub(/^a\//, "", minus); next }
    hdr && /^\+\+\+ / {
      plus = substr($0, 5); sub(/^b\//, "", plus)
      file = (plus == "/dev/null") ? minus : plus
      if (!(file in seen)) { seen[file] = 1; order[++n] = file }
      next
    }
    /^@@/ { hdr = 0; next }
    !hdr && file != "" && /^\+/ { adds[file]++; next }
    !hdr && file != "" && /^-/  { dels[file]++; next }
    END { for (i = 1; i <= n; i++) { f = order[i]; printf "%s\t%d\t%d\n", f, adds[f], dels[f] } }'
}

# Prints the churn number for base..top.
churn_number() {
  local base=$1 top=$2 total=0 net c
  for c in $(changes_in "($base)..($top)"); do
    total=$((total + $(diff_counts -r "$c" | awk -F'\t' '{ s += $2 + $3 } END { print s + 0 }')))
  done
  net=$(diff_counts --from "roots(($base)..($top))-" --to "$top" | awk -F'\t' '{ s += $2 + $3 } END { print s + 0 }')
  echo "$total $net $((total - net))"
}

analyse() {
  local base=$1 top=$2 tmp c f adds dels
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' RETURN

  : >"$tmp/touches"
  for c in $(changes_in "($base)..($top)"); do
    diff_counts -r "$c" | while IFS=$'\t' read -r f adds dels; do
      printf '%s\t%s\t%s\t%s\n' "$c" "$f" "$adds" "$dels"
    done >>"$tmp/touches"
  done

  echo "== Commits (bottom-up)"
  j log -r "($base)..($top)" --reversed --no-graph -T '"  " ++ change_id.short(12) ++ "  " ++ description.first_line() ++ "\n"'
  echo

  echo "== Files touched by more than one commit"
  awk -F'\t' '{ n[$2]++; cs[$2] = cs[$2] " " substr($1, 1, 12) } END { for (f in n) if (n[f] > 1) print "  " f ":" cs[f] }' "$tmp/touches" | sort
  echo

  echo "== Lines added by a commit that don't survive to the top"
  printf '  %-12s %6s %6s %6s  %s\n' commit added kept dropped file
  cut -f2 "$tmp/touches" | sort -u | while IFS= read -r f; do
    if j file annotate -r "$top" -T 'commit.change_id() ++ "\n"' "$f" >"$tmp/ann" 2>/dev/null; then :; else : >"$tmp/ann"; fi
    awk -F'\t' -v f="$f" '$2 == f && $3 > 0' "$tmp/touches" | while IFS=$'\t' read -r c _ adds _; do
      kept=$(grep -cx "$c" "$tmp/ann" || true)
      dropped=$((adds - kept))
      [[ $dropped -gt 0 ]] && printf '  %-12s %6d %6d %6d  %s\n' "$(short "$c")" "$adds" "$kept" "$dropped" "$f"
      true
    done
  done
  echo

  read -r total net churn <<<"$(churn_number "$base" "$top")"
  echo "== Churn: $churn (per-commit changed lines: $total, net diff: $net)"
}

if [[ $# -ge 1 && "$1" != "--orig" ]]; then
  analyse "${2:-trunk()}" "$1"
  exit 0
fi

require_state
if [[ "${1:-}" == "--orig" ]]; then
  analyse "$BASE" "$ORIG_TOP"
else
  analyse "$BASE" "$TMP_BOOKMARK"
  echo
  read -r _ _ before <<<"$(churn_number "$BASE" "$ORIG_TOP")"
  read -r _ _ after <<<"$(churn_number "$BASE" "$TMP_BOOKMARK")"
  echo "== Churn original: $before -> copy: $after"
fi
