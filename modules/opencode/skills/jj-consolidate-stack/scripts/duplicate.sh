#!/usr/bin/env bash
# Duplicate a linear stack so it can be consolidated without touching the original.
#
# Usage: duplicate.sh <top> [base]
#   top   revision at the top of the stack (e.g. a bookmark, or @- )
#   base  revset the stack sits on (default: trunk()); the stack is base..top
#
# Records state in <workspace>/.jj/consolidate-stack/, creates the consolidate-tmp
# bookmark on the copy's top and moves @ onto the copy.
source "$(dirname "$0")/lib.sh"

[[ $# -ge 1 ]] || die "usage: duplicate.sh <top> [base]"
TOP_REV=$1
BASE=${2:-"trunk()"}
STATE=$(state_dir)
STACK="($BASE)..($TOP_REV)"

if [[ -e "$STATE" ]] || [[ -n "$(j bookmark list "$TMP_BOOKMARK" 2>/dev/null)" ]]; then
  die "a consolidation is already in progress (state: $STATE).
Run verify.sh to inspect it, or finish.sh discard to drop it, before starting a new one."
fi

ORIG_TOP=$(change_of "$TOP_REV")
[[ -n "$ORIG_TOP" ]] || die "cannot resolve top revision '$TOP_REV'"

COMMITS=($(changes_in "$STACK"))
[[ ${#COMMITS[@]} -gt 0 ]] || die "stack $STACK is empty"

bad=$(j log -r "$STACK & (merges() | immutable() | conflicts())" --no-graph -T 'change_id.short() ++ " " ++ description.first_line() ++ "\n"')
[[ -z "$bad" ]] || die "stack contains merges, immutable or conflicted commits:
$bad"
[[ $(j log -r "heads($STACK)" --no-graph -T '"x\n"' | wc -l) -eq 1 ]] || die "stack has more than one head; only linear stacks are supported"
[[ $(j log -r "roots($STACK)" --no-graph -T '"x\n"' | wc -l) -eq 1 ]] || die "stack has more than one root; only linear stacks are supported"
[[ "$(change_of "heads($STACK)")" == "$ORIG_TOP" ]] || die "top revision is not the head of $STACK"

mkdir -p "$STATE"
printf '%s\n' "$BASE" >"$STATE/base"
printf '%s\n' "$ORIG_TOP" >"$STATE/orig_top"
j op log -n1 --no-graph -T 'id.short() ++ "\n"' >"$STATE/op"
change_of @ >"$STATE/orig_at"
change_of '@-' >"$STATE/orig_at_parent"
j log -r "$STACK" --no-graph \
  -T 'local_bookmarks.map(|b| b.name() ++ "\t" ++ change_id ++ "\n").join("")' >"$STATE/bookmarks.tsv"

out=$(j duplicate "$STACK" 2>&1) || { rm -rf "$STATE"; die "jj duplicate failed:
$out"; }

# Lines look like: "Duplicated <orig commit> as <dup change> <dup commit> <description>"
: >"$STATE/map.tsv"
while read -r word orig_commit as dup_change _rest; do
  [[ "$word" == "Duplicated" && "$as" == "as" ]] || continue
  oc=$(change_of "$orig_commit")
  dc=$(change_of "$dup_change")
  [[ -n "$oc" && -n "$dc" ]] || { rm -rf "$STATE"; die "could not parse jj duplicate output:
$out"; }
  printf '%s\t%s\t%s\t%s\n' "$oc" "$(commit_of "$orig_commit")" "$dc" \
    "$(j log -r "$oc" --no-graph -T 'description.first_line()')" >>"$STATE/map.tsv"
done <<<"$out"

# Keep map.tsv in stack order (bottom-up).
sorted=$(for c in "${COMMITS[@]}"; do awk -F'\t' -v c="$c" '$1 == c' "$STATE/map.tsv"; done)
printf '%s\n' "$sorted" >"$STATE/map.tsv"
[[ $(wc -l <"$STATE/map.tsv") -eq ${#COMMITS[@]} ]] || { rm -rf "$STATE"; die "mapping incomplete:
$out"; }

DUP_TOP=$(awk -F'\t' -v t="$ORIG_TOP" '$1 == t { print $3 }' "$STATE/map.tsv")
j bookmark create "$TMP_BOOKMARK" -r "$DUP_TOP" >/dev/null 2>&1
j new "$TMP_BOOKMARK" >/dev/null 2>&1

echo "Duplicated ${#COMMITS[@]} commits. original -> copy (bottom-up):"
while IFS=$'\t' read -r oc _ dc desc; do
  printf '  %s -> %s  %s\n' "$(short "$oc")" "$(short "$dc")" "$desc"
done <"$STATE/map.tsv"
if [[ -s "$STATE/bookmarks.tsv" ]]; then
  echo "Bookmarks on the original stack:"
  while IFS=$'\t' read -r b oc; do printf '  %s -> %s\n' "$b" "$(short "$oc")"; done <"$STATE/bookmarks.tsv"
fi
echo "Rollback point: jj op restore $(cat "$STATE/op")"
echo "@ is now on top of the copy ($TMP_BOOKMARK)."
