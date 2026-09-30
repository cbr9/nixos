#!/usr/bin/env bash
# Run a build/test command on every part (bottom-up), in a temporary jj workspace,
# so @ and the main working copy are never touched.
#
# Usage: test-each.sh [--revs <revset>] -- <command...>
#   --revs  commits to check (default: all parts)
#
# Exit 1 if the command fails on any commit.
source "$(dirname "$0")/lib.sh"

REVS=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --revs) REVS=$2; shift 2 ;;
    --) shift; break ;;
    *) break ;;
  esac
done
[[ $# -gt 0 ]] || die "usage: test-each.sh [--revs <revset>] -- <command...>"
if [[ -z "$REVS" ]]; then require_state; REVS=$(parts_revset); fi

COMMITS=($(changes_in "$REVS"))
[[ ${#COMMITS[@]} -gt 0 ]] || die "no commits in $REVS"

NAME="split-test-$$"
WS="${TMPDIR:-/tmp}/$NAME"
cleanup() {
  # The workspace's @ may hold build artifacts; abandon it so nothing leaks into the repo.
  j abandon "$NAME@" >/dev/null 2>&1 || true
  j workspace forget "$NAME" >/dev/null 2>&1 || true
  rm -rf "$WS" "$WS.log"
}
trap cleanup EXIT

j workspace add --name "$NAME" -r "${COMMITS[0]}" "$WS" >/dev/null 2>&1 || die "could not create workspace $WS"

fail=0
for c in "${COMMITS[@]}"; do
  (cd "$WS" && j new "$c" >/dev/null 2>&1) || die "could not check out $c"
  if (cd "$WS" && "$@") >"$WS.log" 2>&1; then
    echo "PASS $(short "$c")  $(desc_of "$c")"
  else
    echo "FAIL $(short "$c")  $(desc_of "$c")"
    tail -n 20 "$WS.log" | sed 's/^/    /'
    fail=1
  fi
  # Drop whatever the command wrote before moving to the next commit.
  (cd "$WS" && j abandon @ >/dev/null 2>&1) || true
done
exit $fail
