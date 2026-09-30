# Shared helpers for the jj-consolidate-stack scripts. Source, don't execute.
set -euo pipefail

TMP_BOOKMARK=consolidate-tmp

die() { echo "error: $*" >&2; exit 1; }
info() { echo "$*" >&2; }

j() { jj --color=never "$@"; }

# All scripts run from the workspace root so diff paths can be passed back to jj.
cd "$(j root 2>/dev/null)" || die "not inside a jj repository"

state_dir() {
  local root
  root=$(j root) || die "not inside a jj repository"
  echo "$root/.jj/consolidate-stack"
}

require_state() {
  STATE=$(state_dir)
  [[ -f "$STATE/map.tsv" ]] || die "no consolidation in progress (run duplicate.sh first)"
  BASE=$(cat "$STATE/base")
  ORIG_TOP=$(cat "$STATE/orig_top")
}

# Full change id of a revision, or empty if it doesn't resolve to exactly one visible commit.
change_of() { j log -r "$1" --no-graph -T 'change_id ++ "\n"' 2>/dev/null | head -n1; }
commit_of() { j log -r "$1" --no-graph -T 'commit_id ++ "\n"' 2>/dev/null | head -n1; }
short() { echo "${1:0:12}"; }

# Newline-separated full change ids of revset, bottom-up.
changes_in() { j log -r "$1" --reversed --no-graph -T 'change_id ++ "\n"'; }

# Visible change ids currently in the duplicated stack.
dup_visible() { changes_in "($BASE)..$TMP_BOOKMARK" 2>/dev/null || true; }

# Succeeds when two revisions have identical trees (optionally limited to paths).
same_tree() {
  local out
  out=$(j diff --from "$1" --to "$2" --summary "${@:3}") || return 2
  [[ -z "$out" ]]
}

# Restore @ to where it was when duplicate.sh ran.
restore_at() {
  local orig_at orig_at_parent
  orig_at=$(cat "$STATE/orig_at")
  orig_at_parent=$(cat "$STATE/orig_at_parent")
  if [[ -n "$(change_of "$orig_at")" ]]; then
    j edit "$orig_at" >/dev/null 2>&1
  else
    j new "$orig_at_parent" >/dev/null 2>&1
  fi
}
