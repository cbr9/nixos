#!/usr/bin/env bash
# Create empty part commits from a plan. Safe to re-run after editing the plan:
# parts that already exist are kept, new ones are created.
#
# Usage: scaffold.sh <plan.tsv>
#
# Plan format: one part per line, tab-separated, '#' starts a comment:
#   <id>  <parent>  <bookmark>  <title>
#   id        short name, [A-Za-z0-9_-]+ (e.g. fix-null, prep, feature)
#   parent    'base' or the id of an earlier line (parents must come first)
#   bookmark  bookmark to create for this part's MR, or '-' (the part is then
#             reviewed as part of the MR of its nearest bookmarked descendant)
#   title     first line of the commit message
source "$(dirname "$0")/lib.sh"
require_state

[[ $# -eq 1 && -f "$1" ]] || die "usage: scaffold.sh <plan.tsv>"
PLAN=$(grep -vE '^[[:space:]]*(#|$)' "$1" || true)
[[ -n "$PLAN" ]] || die "plan is empty"

# Validate everything before creating anything.
seen=" " bms=" "
while IFS=$'\t' read -r id parent bm title extra; do
  [[ -n "$title" && -z "${extra:-}" ]] || die "bad plan line (need 4 tab-separated fields): $id $parent $bm $title"
  [[ "$id" =~ ^[A-Za-z0-9_-]+$ && "$id" != base ]] || die "bad part id '$id'"
  [[ "$seen" != *" $id "* ]] || die "duplicate part id '$id'"
  [[ "$parent" == base || "$seen" == *" $parent "* ]] || die "part '$id': parent '$parent' must be 'base' or an earlier part"
  if [[ "$bm" != - ]]; then
    [[ "$bms" != *" $bm "* ]] || die "bookmark '$bm' used twice"
    if [[ -n "$(j bookmark list "$bm" 2>/dev/null)" ]] && ! cut -f1 "$STATE/bookmarks.tsv" | grep -qx "$bm"; then
      die "bookmark '$bm' already exists and is not on the commit being split"
    fi
    bms+="$bm "
  fi
  seen+="$id "
done <<<"$PLAN"

printf '%s\n' "$PLAN" >"$STATE/plan.tsv"
while IFS=$'\t' read -r id parent bm title; do
  if [[ "$parent" == base ]]; then pch=$BASE; else pch=$(part_change "$parent"); fi
  existing=$(part_change "$id")
  if [[ -n "$existing" && -n "$(change_of "$existing")" ]]; then
    actual=$(change_of "$existing-")
    [[ "$actual" == "$pch" ]] || echo "warning: part '$id' sits on $(short "$actual"), plan says '$parent'. Move it with: jj rebase -s $(short "$existing") -d $(short "$pch")"
    continue
  fi
  out=$(j new --no-edit "$pch" -m "$title" 2>&1)
  ch=$(awk '/^Created new commit/ { print $4; exit }' <<<"$out")
  ch=$(change_of "$ch")
  [[ -n "$ch" ]] || die "could not create part '$id': $out"
  awk -F'\t' -v id="$id" '$1 != id' "$STATE/parts.tsv" >"$STATE/parts.tmp"; mv "$STATE/parts.tmp" "$STATE/parts.tsv"
  printf '%s\t%s\n' "$id" "$ch" >>"$STATE/parts.tsv"
  echo "created part '$id' $(short "$ch") on $parent: $title"
done <"$STATE/plan.tsv"

visible_parts | while IFS=$'\t' read -r id ch; do
  cut -f1 "$STATE/plan.tsv" | grep -qx "$id" ||
    echo "warning: part '$id' ($(short "$ch")) is no longer in the plan. Abandon it (jj abandon $(short "$ch")) or add it back"
done

echo
echo "Fill each part bottom-up: jj edit <part>, then jj restore / hunks.sh apply. Parts:"
visible_parts | while IFS=$'\t' read -r id ch; do printf '  %-16s %s\n' "$id" "$(short "$ch")"; done
