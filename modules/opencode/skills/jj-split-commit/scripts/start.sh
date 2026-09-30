#!/usr/bin/env bash
# Start splitting a commit, or a linear range of commits treated as one change.
#
# Usage: start.sh <top> [base]
#   start.sh X            split commit X (parts are built on X's parent)
#   start.sh X 'trunk()'  split the combined change of trunk()..X
#
# Nothing is rewritten. Records state in <workspace>/.jj/split-commit/ and prints
# the combined change (see analyze.sh).
source "$(dirname "$0")/lib.sh"

[[ $# -ge 1 ]] || die "usage: start.sh <top> [base]"
[[ ! -e "$STATE" ]] || die "a split is already in progress (state: $STATE).
Run verify.sh to inspect it, or finish.sh discard to drop it."

TOP=$(change_of "$1")
[[ -n "$TOP" ]] || die "cannot resolve '$1'"
if [[ $# -ge 2 ]]; then RANGE="($2)..$TOP"; else RANGE="$TOP"; fi

n=$(j log -r "$RANGE" --no-graph -T '"x\n"' | wc -l | tr -d ' ')
[[ $n -gt 0 ]] || die "range $RANGE is empty"
bad=$(j log -r "($RANGE) & (merges() | immutable() | conflicts())" --no-graph -T 'change_id.short() ++ " " ++ description.first_line() ++ "\n"')
[[ -z "$bad" ]] || die "range contains merges, immutable or conflicted commits:
$bad"
[[ $(j log -r "heads($RANGE)" --no-graph -T '"x\n"' | wc -l) -eq 1 ]] || die "range has more than one head; only linear ranges are supported"
[[ $(j log -r "roots($RANGE)" --no-graph -T '"x\n"' | wc -l) -eq 1 ]] || die "range has more than one root; only linear ranges are supported"
[[ "$(change_of "heads($RANGE)")" == "$TOP" ]] || die "'$1' is not the head of $RANGE"
BASE=$(change_of "roots($RANGE)-")
[[ -n "$BASE" ]] || die "cannot determine the base commit"
[[ -n "$(j diff --from "$BASE" --to "$TOP" --summary)" ]] || die "the change is empty"

mkdir -p "$STATE"
echo "$TOP" >"$STATE/source"
echo "$BASE" >"$STATE/base"
j op log -n1 --no-graph -T 'id.short() ++ "\n"' >"$STATE/op"
change_of @ >"$STATE/orig_at"
change_of '@-' >"$STATE/orig_at_parent"
j log -r "$RANGE" --reversed --no-graph \
  -T 'change_id ++ "\t" ++ commit_id ++ "\t" ++ description.first_line() ++ "\n"' >"$STATE/originals.tsv"
j log -r "$RANGE" --no-graph \
  -T 'local_bookmarks.map(|b| b.name() ++ "\t" ++ change_id ++ "\n").join("")' >"$STATE/bookmarks.tsv"
j log -r "$RANGE" --reversed --no-graph \
  -T '"=== " ++ change_id.short(12) ++ "\n" ++ description ++ "\n"' >"$STATE/messages.txt"
: >"$STATE/parts.tsv"

echo "Splitting $n commit(s) on top of $(short "$BASE") ($(desc_of "$BASE"))."
echo "Rollback point: jj op restore $(cat "$STATE/op")"
echo
exec "$(dirname "$0")/analyze.sh"
