#!/usr/bin/env bash
# Finish a consolidation.
#
# Usage:
#   finish.sh adopt [--map <bookmark>=<rev>]... [--dry-run]
#       Replace the original stack with the copy:
#       - every bookmark on the original stack moves to its copy
#         (bookmarks whose copy was abandoned need an explicit --map),
#       - commits built on top of the original (including @) are rebased onto the copy,
#       - the original commits are abandoned, consolidate-tmp and the state are removed.
#       Never pushes. Prints which bookmarks need a force push.
#   finish.sh keep <bookmark-name>
#       Keep both stacks: rename consolidate-tmp, return @ to where it was.
#   finish.sh discard
#       Throw the copy away and return @ to where it was.
source "$(dirname "$0")/lib.sh"
require_state

# Nearest visible copy at or below the given map row (1-based), or empty.
visible_copy_at_or_below() {
  local row=$1 dc
  while [[ $row -ge 1 ]]; do
    dc=$(sed -n "${row}p" "$STATE/map.tsv" | cut -f3)
    if grep -qx "$dc" <<<"$VISIBLE"; then echo "$dc"; return; fi
    row=$((row - 1))
  done
}

row_of() { awk -F'\t' -v c="$1" '$1 == c { print NR }' "$STATE/map.tsv"; }

adopt() {
  local dry=0 maps=() b oc dc target unresolved=0 moves=() r row
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --map) maps+=("$2"); shift 2 ;;
      --dry-run) dry=1; shift ;;
      *) die "unknown option $1" ;;
    esac
  done

  "$(dirname "$0")/verify.sh" -q || die "verify.sh failed; fix the copy before adopting"
  VISIBLE=$(dup_visible)

  # Resolve every bookmark on the original stack.
  while IFS=$'\t' read -r b oc; do
    [[ -n "$b" ]] || continue
    target=""
    for m in "${maps[@]+"${maps[@]}"}"; do
      [[ "${m%%=*}" == "$b" ]] && target=$(change_of "${m#*=}")
    done
    if [[ -z "$target" ]]; then
      dc=$(awk -F'\t' -v c="$oc" '$1 == c { print $3 }' "$STATE/map.tsv")
      if grep -qx "$dc" <<<"$VISIBLE"; then
        target=$dc
      else
        row=$(row_of "$oc")
        echo "UNRESOLVED: bookmark '$b' was on $(short "$oc"), whose copy was abandoned."
        echo "            suggestion: --map $b=$(short "$(visible_copy_at_or_below "$row")")  (nearest copy below it)"
        unresolved=1
        continue
      fi
    fi
    moves+=("$b=$target")
  done <"$STATE/bookmarks.tsv"
  [[ $unresolved -eq 0 ]] || die "pass --map for the unresolved bookmarks (ask the user where they belong)"

  # Commits outside the stack that are built on it (e.g. @ or WIP), and where they go.
  local rebases=()
  for r in $(changes_in "roots(descendants(($BASE)..$ORIG_TOP) ~ (($BASE)..$ORIG_TOP))"); do
    parent=$(change_of "$r-")
    row=$(row_of "$parent")
    target=$(visible_copy_at_or_below "$row")
    [[ -n "$target" ]] || target=$(change_of "roots(($BASE)..$TMP_BOOKMARK)-")
    rebases+=("$r=$target")
  done

  echo "Plan:"
  for m in "${moves[@]+"${moves[@]}"}"; do echo "  bookmark ${m%%=*} -> $(short "${m#*=}")"; done
  for m in "${rebases[@]+"${rebases[@]}"}"; do
    echo "  rebase $(short "${m%%=*}") ($(j log -r "${m%%=*}" --no-graph -T 'description.first_line()')) and descendants onto $(short "${m#*=}")"
  done
  echo "  abandon the original stack ($(wc -l <"$STATE/map.tsv" | tr -d ' ') commits), delete $TMP_BOOKMARK"
  [[ $dry -eq 0 ]] || { echo "(dry run, nothing changed)"; return; }

  for m in "${rebases[@]+"${rebases[@]}"}"; do j rebase -s "${m%%=*}" -d "${m#*=}" >/dev/null; done
  for m in "${moves[@]+"${moves[@]}"}"; do j bookmark set "${m%%=*}" -r "${m#*=}" --allow-backwards >/dev/null 2>&1; done
  if [[ -n "$(j log -r "@ & (($BASE)..$ORIG_TOP)" --no-graph -T '"x"')" ]]; then
    j new "$TMP_BOOKMARK" >/dev/null 2>&1
  fi
  j abandon $(cut -f1 "$STATE/map.tsv") >/dev/null 2>&1
  j bookmark delete "$TMP_BOOKMARK" >/dev/null 2>&1

  echo "Adopted. Rollback: jj op restore $(cat "$STATE/op")"
  for m in "${moves[@]+"${moves[@]}"}"; do
    b=${m%%=*}
    if [[ -n "$(j log -r "remote_bookmarks(exact:\"$b\")" --no-graph -T '"x"' 2>/dev/null)" ]]; then
      echo "  '$b' exists on a remote: pushing it is a force push (jj git push --bookmark $b), only if the user asks."
    fi
  done
  rm -rf "$STATE"
}

keep() {
  [[ $# -eq 1 ]] || die "usage: finish.sh keep <bookmark-name>"
  j bookmark rename "$TMP_BOOKMARK" "$1" >/dev/null 2>&1 || die "could not rename $TMP_BOOKMARK to $1"
  restore_at
  echo "Kept both. The copy is bookmarked as '$1'; the original is unchanged."
  echo "original -> copy mapping:"
  while IFS=$'\t' read -r oc _ dc desc; do printf '  %s -> %s  %s\n' "$(short "$oc")" "$(short "$dc")" "$desc"; done <"$STATE/map.tsv"
  rm -rf "$STATE"
}

discard() {
  restore_at
  j abandon "($BASE)..$TMP_BOOKMARK" >/dev/null 2>&1 || true
  j bookmark delete "$TMP_BOOKMARK" >/dev/null 2>&1 || true
  echo "Discarded the copy. The original stack is unchanged."
  rm -rf "$STATE"
}

case "${1:-}" in
  adopt) shift; adopt "$@" ;;
  keep) shift; keep "$@" ;;
  discard) shift; discard ;;
  *) die "usage: finish.sh adopt [--map b=rev]... [--dry-run] | keep <name> | discard" ;;
esac
