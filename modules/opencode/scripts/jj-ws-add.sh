# Create a jj workspace for an agent under <main checkout>/.ws/<name> and record
# the opencode session that owns it in <workspace>/.jj/opencode-session.
#
# Usage: jj-ws-add <name> [jj workspace add args...]
# Example: jj-ws-add fix-login-timeout -r main -m 'fix: login timeout'

if [[ $# -lt 1 || $1 == -* ]]; then
  echo "usage: jj-ws-add <name> [jj workspace add args...]" >&2
  exit 2
fi
name=$1
shift

root=$(jj workspace root)
# A secondary workspace points at the shared store through .jj/repo,
# relative to its .jj directory. The main checkout holds the store itself.
if [[ -f "$root/.jj/repo" ]]; then
  store=$(cd "$root/.jj" && cd "$(cat repo)" && pwd)
  main=$(dirname "$(dirname "$store")")
else
  main=$root
fi

dest="$main/.ws/$name"
if [[ -e $dest ]]; then
  echo "error: $dest already exists" >&2
  exit 1
fi
mkdir -p "$(dirname "$dest")"

# Keep the workspaces inside the main checkout out of its snapshots.
if [[ -d "$main/.git" ]]; then
  exclude="$main/.git/info/exclude"
else
  exclude="$(cd "$main/.jj/repo/store" && cd "$(cat git_target)" && pwd)/info/exclude"
fi
mkdir -p "$(dirname "$exclude")"
grep -qxF '/.ws/' "$exclude" 2>/dev/null || printf '/.ws/\n' >>"$exclude"

jj -R "$root" workspace add --name "$name" "$@" "$dest"

# Submodules under vendor/ directories are not checked out by jj; link the
# main checkout's copies (e.g. example-repo) instead of leaving them empty.
if [[ -f "$main/.gitmodules" ]]; then
  while read -r path; do
    [[ $path == */vendor/* && -d "$main/$path" ]] || continue
    target="$dest/$path"
    if [[ -d $target && ! -L $target ]]; then
      rmdir "$target" 2>/dev/null || continue
    fi
    mkdir -p "$(dirname "$target")"
    ln -s "$main/$path" "$target"
  done < <(sed -n 's/^[[:space:]]*path = //p' "$main/.gitmodules")
fi

if [[ -n ${OPENCODE_SESSION_ID:-} ]]; then
  printf '%s\n' "$OPENCODE_SESSION_ID" >"$dest/.jj/opencode-session"
fi

echo "$dest"
