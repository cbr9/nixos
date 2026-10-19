# Create a jj workspace for an agent under ~/Code/.ws/<repo>/<name> and record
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
repo=$(basename "$main")

dest="$HOME/Code/.ws/$repo/$name"
if [[ -e $dest ]]; then
  echo "error: $dest already exists" >&2
  exit 1
fi
mkdir -p "$(dirname "$dest")"

jj -R "$root" workspace add --name "$name" "$@" "$dest"

if [[ -n ${OPENCODE_SESSION_ID:-} ]]; then
  printf '%s\n' "$OPENCODE_SESSION_ID" >"$dest/.jj/opencode-session"
fi

echo "$dest"
