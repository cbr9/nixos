#!/usr/bin/env bash
# Self-test for the jj-split-commit skill. Builds throwaway repos, splits a mixed
# commit (bug fix + prep + feature + tests) and checks every script plus the jj
# behaviour the skill relies on. Run after upgrading jj. Uses an isolated jj
# config; never touches your repos.
#
# Usage: selftest.sh [-v]
set -euo pipefail
trap 'echo "selftest aborted at line $LINENO" >&2' ERR

S=$(cd "$(dirname "$0")" && pwd)
VERBOSE=0
[[ "${1:-}" == "-v" ]] && VERBOSE=1
ROOT=$(mktemp -d "${TMPDIR:-/tmp}/jj-split-selftest.XXXXXX")
trap 'rm -rf "$ROOT"' EXIT
export JJ_CONFIG="$ROOT/config.toml"
cat >"$JJ_CONFIG" <<'EOF'
[user]
name = "selftest"
email = "selftest@example.com"
[ui]
paginate = "never"
EOF

PASS=0 FAIL=0
ok() { PASS=$((PASS + 1)); echo "  ok   $*"; }
ko() { FAIL=$((FAIL + 1)); echo "  FAIL $*"; }
check() { local d=$1; shift; if "$@" >"$ROOT/out" 2>&1; then ok "$d"; else ko "$d"; sed 's/^/       /' "$ROOT/out"; fi; }
check_fails() { local d=$1; shift; if "$@" >"$ROOT/out" 2>&1; then ko "$d (expected failure)"; sed 's/^/       /' "$ROOT/out"; else ok "$d"; fi; }
check_exit() { local d=$1 want=$2 rc=0; shift 2; "$@" >"$ROOT/out" 2>&1 || rc=$?; if [[ $rc -eq $want ]]; then ok "$d"; else ko "$d (exit $rc, want $want)"; sed 's/^/       /' "$ROOT/out"; fi; }
run() { if [[ $VERBOSE -eq 1 ]]; then "$@"; else "$@" >/dev/null 2>&1; fi; }

j() { jj --color=never "$@"; }
cid() { j log -r "$1" --no-graph -T 'change_id' 2>/dev/null; }
part() { awk -F'\t' -v id="$1" '$1 == id { print $2 }' "$(j root)/.jj/split-commit/parts.tsv"; }
content() { j file show -r "$1" "$2" 2>/dev/null; }
same() { [[ -z "$(j diff --from "$1" --to "$2" --summary)" ]]; }
no_state() { [[ ! -e "$(j root)/.jj/split-commit" ]]; }
bookmark_at() { [[ "$(cid "$1")" == "$2" ]]; }
tab() { printf '%s\t%s\t%s\t%s\n' "$@"; }

init_repo() {
  mkdir -p "$ROOT/$1" && cd "$ROOT/$1"
  j git init >/dev/null 2>&1
  printf 'def div(a, b):\n    return a / b\n\n\ndef greet(name):\n    return "hi " + name\n' >app.py
  j commit -m base >/dev/null 2>&1
  j bookmark create main -r @- >/dev/null 2>&1
}

# One "big" commit: fixes div, adds util.fmt, uses it in greet, adds shout + tests.
big_change() {
  cat >app.py <<'EOF'
from util import fmt


def div(a, b):
    if b == 0:
        return None
    return a / b


def greet(name):
    return "hi " + fmt(name)


def shout(name):
    return greet(name).upper()
EOF
  printf 'def fmt(s):\n    return s.strip()\n' >util.py
  printf 'from app import shout\n\nassert shout(" x ") == "HI X"\n' >test_app.py
}

echo "== jj $(jj --version | awk '{print $2}')"

echo "== jj behaviour the skill relies on"
init_repo behaviour
out=$(j new --no-edit main -m probe 2>&1)
check "jj new --no-edit prints 'Created new commit <change> ...'" grep -qE '^Created new commit [a-z]+ ' <<<"$out"
gone=$(awk '/^Created new commit/ { print $4 }' <<<"$out")
j abandon "$gone" >/dev/null 2>&1
check "abandoned change ids no longer resolve" test -z "$(cid "$gone")"
printf 'x\n' >'we ird(1).txt'; j commit -m w >/dev/null 2>&1
check "root-file: fileset handles special characters" test "$(j file show -r @- 'root-file:"we ird(1).txt"')" == x

echo "== hunks.sh edge cases"
init_repo hunks
printf '1\n2\n3\n4\n5\n6\n' >f.txt; j commit -m f >/dev/null 2>&1
printf '0\n1\n2\n4\n5b\n6\n7\n' >f.txt; printf 'n1\nn2\n' >new.txt; j commit -m target >/dev/null 2>&1
T=$(cid @-)
run "$S/start.sh" "$T"
run j new "$T-"
check "list finds 4 hunks (insert top, delete, change, append)" grep -q '4 hunk(s)' <<<"$("$S/hunks.sh" list f.txt)"
run "$S/hunks.sh" apply f.txt 2,4
check "apply 2,4 (delete line 3, append 7)" test "$(cat f.txt)" == "$(printf '1\n2\n4\n5\n6\n7')"
check "remaining hunks renumber (2 left)" grep -q '2 hunk(s)' <<<"$("$S/hunks.sh" list f.txt)"
run "$S/hunks.sh" apply f.txt all
check "apply all: f.txt equals target" test "$(cat f.txt)" == "$(content "$T" f.txt)"
run "$S/hunks.sh" apply new.txt all
check "new file created from hunks" test "$(cat new.txt)" == "$(printf 'n1\nn2')"
check_exit "deleted/binary files are refused with a hint (exit 3)" 3 "$S/hunks.sh" list gone.txt --to "$T-"
run "$S/finish.sh" discard

echo "== split one commit into fix / prep / feature"
init_repo split
big_change; j describe -m "Big change" >/dev/null 2>&1
j bookmark create big -r @ >/dev/null 2>&1
j new -m WIP >/dev/null 2>&1; printf 'wip\n' >wip.txt
SRC=$(cid big) W=$(cid @)
W_TREE=$(j log -r @ --no-graph -T commit_id)
ORIG_COMMIT=$(j log -r big --no-graph -T commit_id)

check "start.sh" run "$S/start.sh" big
check_fails "start.sh refuses while a split is in progress" "$S/start.sh" big
check "analyze.sh lists the 3 app.py hunks" grep -qE "app.py .* 3 hunk" <<<"$("$S/analyze.sh")"
{
  echo "# id	parent	bookmark	title"
  tab fix base fix-div "Fix division by zero"
  tab prep base prep-util "Add util.fmt"
  tab feature prep feature "Add shout"
} >"$ROOT/plan.tsv"
check "scaffold.sh" run "$S/scaffold.sh" "$ROOT/plan.tsv"
check "scaffold.sh is idempotent" test "$("$S/scaffold.sh" "$ROOT/plan.tsv" | grep -c '^created' || true)" -eq 0
check_exit "verify.sh: incomplete before filling (exit 2)" 2 "$S/verify.sh"

run j edit "$(part fix)"
run "$S/hunks.sh" apply app.py 2
check "fix part: only the div fix" test "$(j diff -r @ --summary)" == "M app.py"
check "fix part: div fixed, greet untouched" grep -q 'return "hi " + name' app.py

run j edit "$(part prep)"
run j restore --from "$SRC" util.py
check "prep part: adds util.py only" test "$(j diff -r @ --summary)" == "A util.py"

run j edit "$(part feature)"
listing=$("$S/hunks.sh" list app.py)
check "feature part sees 3 hunks (import, fix, greet+shout)" grep -q "3 hunk(s)" <<<"$listing"
run "$S/hunks.sh" apply app.py 1,3
run j restore --from "$SRC" test_app.py
check_fails "feature part does not contain the fix" grep -q 'if b == 0' app.py
check "verify.sh: complete (exit 0)" "$S/verify.sh"
check "original untouched" test "$(j log -r "$SRC" --no-graph -T commit_id)" == "$ORIG_COMMIT"
check "mrs.sh: feature targets prep-util" grep -qE '^feature +prep-util +feature' <<<"$("$S/mrs.sh")"
check "mrs.sh: fix-div targets main" grep -qE '^fix-div +main ' <<<"$("$S/mrs.sh")"
check "test-each.sh passes a passing command" run "$S/test-each.sh" -- test -f app.py
check_fails "test-each.sh catches a part that doesn't build (no util.py in fix)" "$S/test-each.sh" -- test -f util.py
check "test-each.sh leaves no workspace behind" test "$(j workspace list | wc -l | tr -d ' ')" -eq 1

check_fails "adopt refuses an unresolved original bookmark" "$S/finish.sh" adopt
check_fails "adopt refuses descendants with several heads without a choice" "$S/finish.sh" adopt --map big=feature
check "adopt --dry-run" run "$S/finish.sh" adopt --map big=feature --merge-descendants --dry-run
check "adopt" run "$S/finish.sh" adopt --map big=feature --merge-descendants
F=$(cid feature) X=$(cid fix-div)
check "bookmarks created (fix-div, prep-util, feature)" test -n "$(cid fix-div)" -a -n "$(cid prep-util)" -a -n "$F"
check "original bookmark moved to the mapped part" bookmark_at big "$F"
check "WIP rebased onto a merge of the heads" test "$(j log -r "$W-" --no-graph -T 'parents.len()')" -eq 2
check "WIP tree unchanged" same "$W_TREE" "$W"
check "original abandoned" test -z "$(cid "$SRC")"
check "state removed" no_state

echo "== range input, keep, discard"
init_repo range
printf 'a\n' >a.txt; j commit -m "WIP 1" >/dev/null 2>&1
printf 'a\nb\n' >a.txt; printf 'c\n' >c.txt; j commit -m "WIP 2" >/dev/null 2>&1
TOP=$(cid @-)
# @ is an empty commit on TOP. jj abandons it when we move away, so check where @ lands instead.
at_back() { [[ "$(cid @-)" == "$TOP" ]] && [[ "$(j log -r @ --no-graph -T 'if(empty, "y")')" == y ]]; }
check "start.sh on a range" run "$S/start.sh" "$TOP" main
{ tab one base part-a "Add a.txt"; tab two base part-c "Add c.txt"; } >"$ROOT/plan2.tsv"
run "$S/scaffold.sh" "$ROOT/plan2.tsv"
run j edit "$(part one)"; run j restore --from "$TOP" a.txt
run j edit "$(part two)"; run j restore --from "$TOP" c.txt
check "verify.sh: two independent parts reproduce the range" "$S/verify.sh"
check "keep" run "$S/finish.sh" keep
check "keep: bookmarks created" test -n "$(cid part-a)" -a -n "$(cid part-c)"
check "keep: original untouched" test "$(cid "$TOP")" == "$TOP"
check "keep: @ back on the original" at_back

check "start.sh again" run "$S/start.sh" "$TOP" main
{ tab one base x-a "Add a"; tab two one x-b "Add b"; } >"$ROOT/plan3.tsv"
run "$S/scaffold.sh" "$ROOT/plan3.tsv"
run j edit "$(part one)"; printf 'a\n' >a.txt
run j edit "$(part two)"; printf 'b\n' >b.txt
check_exit "verify.sh: wrong content is reported as incomplete" 2 "$S/verify.sh"
P1=$(part one)
check "discard" run "$S/finish.sh" discard
check "discard: parts abandoned" test -z "$(cid "$P1")"
check "discard: @ back on the original" at_back
check "discard: state removed" no_state

echo
echo "passed: $PASS  failed: $FAIL"
[[ $FAIL -eq 0 ]]
