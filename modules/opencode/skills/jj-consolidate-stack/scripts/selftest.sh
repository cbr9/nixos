#!/usr/bin/env bash
# Self-test for the jj-consolidate-stack skill. Builds throwaway repos with known
# churn patterns and checks the jj behaviour the skill relies on plus every script.
# Run after upgrading jj. Uses an isolated jj config; never touches your repos.
#
# Usage: selftest.sh [-v]
set -euo pipefail
trap 'echo "selftest aborted at line $LINENO" >&2' ERR

S=$(cd "$(dirname "$0")" && pwd)
VERBOSE=0
[[ "${1:-}" == "-v" ]] && VERBOSE=1
ROOT=$(mktemp -d "${TMPDIR:-/tmp}/jj-consolidate-selftest.XXXXXX")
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
run() { if [[ $VERBOSE -eq 1 ]]; then "$@"; else "$@" >/dev/null 2>&1; fi; }

j() { jj --color=never "$@"; }
cid() { j log -r "$1" --no-graph -T 'change_id' 2>/dev/null; }
by_desc() { j log -r "description(exact:\"$1\n\") & ~::$2" --no-graph -T 'change_id' | head -c 32; }
content() { j file show -r "$1" "$2" 2>/dev/null; }
is_empty() { [[ "$(j log -r "$1" --no-graph -T 'if(empty, "y", "n")')" == y ]]; }
has_conflict() { [[ "$(j log -r "$1" --no-graph -T 'if(conflict, "y", "n")')" == y ]]; }
no_state() { [[ ! -e "$(j root)/.jj/consolidate-stack" ]]; }
bookmark_at() { [[ "$(cid "$1")" == "$2" ]]; }
bookmark_missing() { [[ -z "$(j bookmark list "$1")" ]]; }
same() { [[ -z "$(j diff --from "$1" --to "$2" --summary)" ]]; }

# base <- A <- B(part1) <- C <- D(feat) <- W (wip, @ on top)
make_repo() {
  local d=$ROOT/$1
  mkdir -p "$d" && cd "$d"
  j git init >/dev/null 2>&1
  j config set --repo 'revset-aliases."trunk()"' main
  printf 'base\n' >f; j commit -m base >/dev/null 2>&1
  j bookmark create main -r @- >/dev/null 2>&1
  printf 'base\nfoo = 1\nbar = 2\n' >f; printf 'tmp\n' >scratch.txt; j commit -m A >/dev/null 2>&1
  printf 'b\n' >g; j commit -m B >/dev/null 2>&1
  j bookmark create part1 -r @- >/dev/null 2>&1
  printf 'def helper(): pass\n' >h.py; j commit -m C >/dev/null 2>&1
  printf 'base\nfoo = 42\nbar = 2\n' >f; rm scratch.txt; printf 'b\nc\n' >g; j commit -m D >/dev/null 2>&1
  j bookmark create feat -r @- >/dev/null 2>&1
  printf 'wip\n' >w.txt; j describe -m W >/dev/null 2>&1
}

echo "== jj $(jj --version | awk '{print $2}')"

echo "== jj behaviour the skill relies on"
make_repo behaviour
j new 'description(exact:"C\n")' >/dev/null 2>&1
printf 'x\n' >x; j commit -m X >/dev/null 2>&1
j bookmark create probe -r @- >/dev/null 2>&1
X=$(cid probe) PARENT=$(cid probe-)
j abandon --retain-bookmarks "$X" >/dev/null 2>&1
check "abandon --retain-bookmarks moves bookmark to parent" bookmark_at probe "$PARENT"
j new "$PARENT" >/dev/null 2>&1; printf 'y\n' >y; j commit -m Y >/dev/null 2>&1
j bookmark set probe -r @- >/dev/null 2>&1
j squash -u --from probe --into "$PARENT" >/dev/null 2>&1
check "squash of an emptied source moves its bookmark to the parent" bookmark_at probe "$PARENT"
j new "$PARENT" >/dev/null 2>&1; printf 'z\n' >z; j commit -m Z >/dev/null 2>&1
j bookmark set probe -r @- --allow-backwards >/dev/null 2>&1
j abandon probe >/dev/null 2>&1
check "plain abandon deletes the bookmark (why --retain-bookmarks is needed)" bookmark_missing probe
out=$(j duplicate "$(cid part1)" 2>&1)
check "jj duplicate output format is 'Duplicated <commit> as <change> ...'" grep -qE '^Duplicated [0-9a-f]+ as [a-z]+ ' <<<"$out"

# Renames: absorb only moves the deletion (documented pitfall); squashing both paths works.
j new main >/dev/null 2>&1
printf 'l1\nl2\n' >x.py; j commit -m RA >/dev/null 2>&1; RA=$(cid @-)
printf 'o\n' >o; j commit -m RB >/dev/null 2>&1
rm x.py; printf 'l1\nl2\nl3\n' >y.py; j commit -m RD >/dev/null 2>&1; RD=$(cid @-)
j absorb --from "$RD" --into "$RA::$RD-" >/dev/null 2>&1
check "absorb on a rename empties the adding commit (pitfall still present)" is_empty "$RA"
j undo >/dev/null 2>&1
j squash -u --from "$RD" --into "$RA" x.py y.py >/dev/null 2>&1
check "squash with both paths makes A add y.py directly" test "$(j diff -r "$RA" --summary)" == "A y.py"

echo "== full run: duplicate, absorb, manual move, verify, churn, test-each, adopt"
make_repo adopt
ORIG_W=$(cid @)
ORIG_TREE_W=$(j log -r @ --no-graph -T commit_id)
check "duplicate.sh" run "$S/duplicate.sh" feat
check_fails "duplicate.sh refuses while a consolidation is in progress" "$S/duplicate.sh" feat
check "verify.sh passes on a fresh copy" "$S/verify.sh"
before=$("$S/churn.sh" | sed -n 's/^== Churn original: \([0-9]*\) -> copy: \([0-9]*\)$/\1/p')
check "churn.sh reports churn in the original ($before)" test "${before:-0}" -gt 0

A=$(by_desc A feat) B=$(by_desc B feat) D=$(by_desc D feat)
run j absorb --from "$D" --into "$A::$D-"
check "absorb moved foo = 42 into A" grep -qx 'foo = 42' <<<"$(content "$A" f)"
check_fails "absorb removed scratch.txt from A" content "$A" scratch.txt
check "verify.sh passes after absorb" "$S/verify.sh"

run j new "$B"
printf 'b\nc\n' >g
run j squash -u
check "manual move: D no longer touches g" test -z "$(j diff -r "$D" --summary)"
check "manual move: no conflicts" test -z "$(j log -r "main..consolidate-tmp & conflicts()" --no-graph -T 'change_id')"
check "verify.sh passes after manual move" "$S/verify.sh"
check "D is now empty" is_empty "$D"
run j new consolidate-tmp
run j abandon --retain-bookmarks "$D"
check "consolidate-tmp survives abandoning the copy's top" test -n "$(cid consolidate-tmp)"
check "verify.sh passes after abandoning D" "$S/verify.sh"

after=$("$S/churn.sh" | sed -n 's/^== Churn original: \([0-9]*\) -> copy: \([0-9]*\)$/\2/p')
check "churn went down ($before -> $after)" test "${after:-99}" -lt "$before"
check "interdiff.sh runs" run "$S/interdiff.sh" --stat
check "test-each.sh passes a passing command" run "$S/test-each.sh" -- test -f f
check_fails "test-each.sh reports a failing command" "$S/test-each.sh" -- test -f scratch.txt
check "test-each.sh leaves no workspace behind" test "$(j workspace list | wc -l | tr -d ' ')" -eq 1

check_fails "adopt refuses when a bookmark's copy was abandoned" "$S/finish.sh" adopt
C=$(by_desc C feat)
check "adopt --dry-run" run "$S/finish.sh" adopt --map "feat=$C" --dry-run
check "adopt" run "$S/finish.sh" adopt --map "feat=$C"
check "part1 moved to the copy of B" bookmark_at part1 "$B"
check "feat moved to the mapped commit" bookmark_at feat "$C"
check "WIP commit was rebased onto the copy" test "$(cid "$ORIG_W-")" == "$C"
check "WIP tree unchanged" same "$ORIG_TREE_W" "$ORIG_W"
check "original stack abandoned" test -z "$(j log -r 'main..feat & description(exact:"D\n")' --no-graph -T change_id)"
check "consolidate-tmp removed" bookmark_missing consolidate-tmp
check "state removed" no_state
check "no stray commits (A, B, C, W)" test "$(j log -r '(main..visible_heads()) ~ (@ & empty())' --no-graph -T '"x\n"' | wc -l | tr -d ' ')" -eq 4

echo "== discard, and resolving a conflict by restoring from the original"
make_repo discard
ORIG_IDS=$(j log -r 'main..feat' --no-graph -T 'commit_id ++ "\n"')
ORIG_AT=$(cid @)
check "duplicate.sh" run "$S/duplicate.sh" feat
A=$(by_desc A feat) D=$(by_desc D feat)
run j new "$A"
printf 'base\nfoo = 7\nbar = 2\n' >f
run j squash -u
check "a conflicting edit to A conflicts D" has_conflict "$D"
run j restore --from feat --into "$D"
check "restore --from <original> --into <copy> resolves it" test -z "$(j log -r "main..consolidate-tmp & conflicts()" --no-graph -T change_id)"
check "verify.sh passes after the restore" "$S/verify.sh"
check "discard" run "$S/finish.sh" discard
check "original commits unchanged" test "$(j log -r 'main..feat' --no-graph -T 'commit_id ++ "\n"')" == "$ORIG_IDS"
check "copy removed" test "$(j log -r 'description(exact:"A\n")' --no-graph -T '"x\n"' | wc -l | tr -d ' ')" -eq 1
check "@ restored" test "$(cid @)" == "$ORIG_AT"
check "state removed" no_state

echo "== keep"
make_repo keep
check "duplicate.sh" run "$S/duplicate.sh" feat
check "keep" run "$S/finish.sh" keep feat-clean
check "copy bookmarked as feat-clean" test -n "$(cid feat-clean)"
check "original feat untouched" test "$(j log -r feat --no-graph -T 'description.first_line()')" == D
check "state removed" no_state

echo
echo "passed: $PASS  failed: $FAIL"
[[ $FAIL -eq 0 ]]
