#!/usr/bin/env bash
# Show the parts as MRs: graph, and for each bookmark the branch its MR should
# target. Warns about parts that would be in no MR, or in several.
#
# Usage: mrs.sh
source "$(dirname "$0")/lib.sh"
require_state
[[ -f "$STATE/plan.tsv" ]] || die "no plan yet (run scaffold.sh)"

PREV=$(parts_revset)
j log -r "$BASE | ($PREV)" -T 'change_id.short(12) ++ " " ++ description.first_line() ++ "\n"'

base_branch=$(j log -r "$BASE" --no-graph -T 'local_bookmarks.map(|b| b.name()).join(",")')
[[ -n "$base_branch" ]] || base_branch=$(j log -r "$BASE" --no-graph -T 'remote_bookmarks.map(|b| b.name()).join(",")')
[[ -n "$base_branch" ]] || base_branch="(no branch on base $(short "$BASE"); usually the default branch)"

bm_of() { awk -F'\t' -v id="$1" '$1 == id { print $3 }' "$STATE/plan.tsv"; }
parent_of() { awk -F'\t' -v id="$1" '$1 == id { print $2 }' "$STATE/plan.tsv"; }

echo
echo "bookmark                       target                         parts in this MR"
while IFS=$'\t' read -r id _ bm _; do
  [[ "$bm" != - ]] || continue
  # Parts in this MR: this one plus unbookmarked ancestors up to the next bookmark.
  members=$id p=$(parent_of "$id")
  while [[ "$p" != base && "$(bm_of "$p")" == - ]]; do members="$p $members"; p=$(parent_of "$p"); done
  if [[ "$p" == base ]]; then target=$base_branch; else target=$(bm_of "$p"); fi
  printf '%-30s %-30s %s\n' "$bm" "$target" "$members"
done <"$STATE/plan.tsv"

# Every part should belong to exactly one MR.
while IFS=$'\t' read -r id _ bm _; do
  [[ "$bm" == - ]] || continue
  n=0
  while IFS=$'\t' read -r cid cparent cbm _; do
    [[ "$cbm" != - ]] || continue
    p=$cid
    while [[ "$p" != base ]]; do
      [[ "$p" == "$id" ]] && { n=$((n + 1)); break; }
      p=$(parent_of "$p")
      [[ "$p" == base || "$(bm_of "$p")" == - ]] || break
    done
  done <"$STATE/plan.tsv"
  if [[ $n -eq 0 ]]; then echo "warning: part '$id' has no bookmark and no bookmarked descendant; it would not be in any MR"; fi
  if [[ $n -gt 1 ]]; then echo "warning: part '$id' has no bookmark and would be in $n MRs; give it its own bookmark"; fi
done <"$STATE/plan.tsv"
