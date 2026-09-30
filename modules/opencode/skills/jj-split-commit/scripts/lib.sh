# Shared helpers for the jj-split-commit scripts. Source, don't execute.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

j() { jj --color=never "$@"; }

# All scripts run from the workspace root so repo-relative paths work.
cd "$(j root 2>/dev/null)" || die "not inside a jj repository"
STATE="$(pwd)/.jj/split-commit"

require_state() {
  [[ -f "$STATE/source" ]] || die "no split in progress (run start.sh first)"
  BASE=$(cat "$STATE/base")    # change id of the commit the parts are built on
  SOURCE=$(cat "$STATE/source") # change id of the top of the source range
}

change_of() { j log -r "$1" --no-graph -T 'change_id ++ "\n"' 2>/dev/null | head -n1; }
commit_of() { j log -r "$1" --no-graph -T 'commit_id ++ "\n"' 2>/dev/null | head -n1; }
short() { echo "${1:0:12}"; }
desc_of() { j log -r "$1" --no-graph -T 'description.first_line()' 2>/dev/null; }
changes_in() { j log -r "$1" --reversed --no-graph -T 'change_id ++ "\n"'; }

# Exact, workspace-relative fileset for a path (handles spaces and special characters).
fs() { local p=${1//\\/\\\\}; p=${p//\"/\\\"}; printf 'root-file:"%s"' "$p"; }

# Parts: lines of "id<TAB>change" in $STATE/parts.tsv, limited to commits that still exist.
visible_parts() {
  [[ -f "$STATE/parts.tsv" ]] || return 0
  local id ch
  while IFS=$'\t' read -r id ch; do
    # Abandoned change ids don't resolve.
    [[ -n "$(change_of "$ch")" ]] && printf '%s\t%s\n' "$id" "$ch"
    true
  done <"$STATE/parts.tsv"
}

part_change() { awk -F'\t' -v id="$1" '$1 == id { print $2 }' "$STATE/parts.tsv"; }

# Revset of all visible parts (or none()).
parts_revset() {
  local r
  r=$(visible_parts | cut -f2 | paste -sd'|' -)
  echo "${r:-none()}"
}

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
