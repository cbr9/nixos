# List the workspaces of a jj repository and remove the finished ones.
#
# A workspace counts as merged when every non-empty or described commit it
# sits on is already in trunk(). Removing a workspace abandons its empty
# working-copy commit, forgets the workspace, and deletes its directory and
# its scratch directory in $TMPDIR/opencode/<name>.

usage() {
  cat <<'EOF'
usage: jj-ws-gc                    list the workspaces (default)
       jj-ws-gc --merged           remove every merged workspace except the current one
       jj-ws-gc --remove NAME...   remove the named workspaces
       jj-ws-gc --force ...        also remove workspaces with unmerged commits
EOF
}

merged=0
force=0
remove=()
while [[ $# -gt 0 ]]; do
  case $1 in
  --merged) merged=1 ;;
  --force) force=1 ;;
  --remove)
    shift
    while [[ $# -gt 0 && $1 != --* ]]; do
      remove+=("$1")
      shift
    done
    continue
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    echo "unknown argument: $1" >&2
    usage >&2
    exit 2
    ;;
  esac
  shift
done

declare -A roots=()
names=()
current=""
main_root=""
while IFS=$'\t' read -r name root is_current; do
  names+=("$name")
  roots[$name]=$root
  if [[ $is_current == true ]]; then
    current=$name
  fi
  if [[ $name == default ]]; then
    main_root=$root
  fi
done < <(jj workspace list -T 'name ++ "\t" ++ root ++ "\t" ++ target.current_working_copy() ++ "\n"')
main_root=${main_root:-$(jj workspace root)}

j() { jj -R "$main_root" --ignore-working-copy "$@"; }

# Sets ws_status, ws_unmerged, ws_age and ws_session for workspace $1.
inspect() {
  local name=$1 root=${roots[$1]} snapshot=ok
  # Snapshot the workspace first so uncommitted files count as unmerged work.
  if [[ ! -d $root ]]; then
    snapshot=missing
  elif ! jj -R "$root" --quiet status >/dev/null 2>&1; then
    snapshot=stale
  fi
  ws_session=$(cat "$root/.jj/opencode-session" 2>/dev/null || echo "-")
  ws_age=$(j log -r "heads(::\"$name\"@ ~ (empty() & description(exact:\"\")))" --no-graph \
    -T 'committer.timestamp().ago() ++ "\n"' 2>/dev/null | head -n1 || true)
  ws_unmerged=$(j log -r "::\"$name\"@ ~ ::trunk() ~ (empty() & description(exact:\"\"))" --no-graph \
    -T 'commit_id ++ "\n"' 2>/dev/null | wc -l | tr -d ' ' || true)
  if [[ $snapshot != ok ]]; then
    ws_status=$snapshot
  elif [[ $ws_unmerged == 0 ]]; then
    ws_status=merged
  else
    ws_status="$ws_unmerged unmerged"
  fi
}

remove_ws() {
  local name=$1 root=${roots[$1]:-}
  if [[ -z $root ]]; then
    echo "skip $name: no such workspace" >&2
    return 1
  fi
  if [[ $name == default || $root == "$main_root" ]]; then
    echo "skip $name: refusing to remove the main checkout" >&2
    return 1
  fi
  # inspect snapshots the workspace, so uncommitted files count as unmerged work.
  inspect "$name"
  if [[ $ws_status != merged && $ws_status != missing && $force == 0 ]]; then
    echo "skip $name: $ws_status (use --force to remove anyway)" >&2
    return 1
  fi
  j abandon -r "\"$name\"@ & empty() & description(exact:\"\") & heads(all())" >/dev/null 2>&1 || true
  j workspace forget "$name"
  rm -rf "$root" "${TMPDIR:-/tmp}/opencode/$name"
  echo "removed $name ($root)"
}

if [[ ${#remove[@]} -gt 0 ]]; then
  failed=0
  for name in "${remove[@]}"; do
    remove_ws "$name" || failed=1
  done
  exit "$failed"
fi

if [[ $merged == 1 ]]; then
  for name in "${names[@]}"; do
    [[ $name == default || $name == "$current" ]] && continue
    inspect "$name"
    if [[ $ws_status == merged || $ws_status == missing ]]; then
      remove_ws "$name" || true
    fi
  done
  exit 0
fi

printf '%-24s %-14s %-16s %-32s %s\n' WORKSPACE STATUS LAST-CHANGE SESSION PATH
for name in "${names[@]}"; do
  [[ $name == default ]] && continue
  inspect "$name"
  label=$name
  [[ $name == "$current" ]] && label="$name (current)"
  printf '%-24s %-14s %-16s %-32s %s\n' "$label" "$ws_status" "${ws_age:--}" "$ws_session" "${roots[$name]}"
done
