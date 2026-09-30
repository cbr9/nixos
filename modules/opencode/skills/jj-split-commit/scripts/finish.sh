#!/usr/bin/env bash
# Finish a split.
#
# Usage:
#   finish.sh adopt [--map <bookmark>=<part>]... [--drop <bookmark>]...
#                   [--descendants-onto <part> | --merge-descendants] [--dry-run]
#       The parts replace the original commit(s):
#       - creates the plan's bookmarks on the parts (a plan bookmark may reuse a
#         bookmark from the original, which then moves),
#       - other bookmarks on the originals need --map (move to a part) or --drop,
#       - commits built on the originals (WIP, @) are rebased onto the single head
#         part; with several heads pass --descendants-onto or --merge-descendants,
#       - abandons the originals and removes the state. Never pushes.
#   finish.sh keep
#       Create the plan's bookmarks on the parts, keep the originals as they are.
#   finish.sh discard
#       Abandon the parts, return @ to where it was.
source "$(dirname "$0")/lib.sh"
require_state

plan_bookmarks() { awk -F'\t' '$3 != "-" { print $1 "\t" $3 }' "$STATE/plan.tsv"; }
ORIG_SET=$(cut -f1 "$STATE/originals.tsv" | paste -sd'|' -)

adopt() {
  local dry=0 maps=() drops=() onto="" merge=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --map) maps+=("$2"); shift 2 ;;
      --drop) drops+=("$2"); shift 2 ;;
      --descendants-onto) onto=$2; shift 2 ;;
      --merge-descendants) merge=1; shift ;;
      --dry-run) dry=1; shift ;;
      *) die "unknown option $1" ;;
    esac
  done
  "$(dirname "$0")/verify.sh" -q || die "verify.sh is not OK; finish distributing the change first"

  local sets=() id bm ch b unresolved=0 m
  while IFS=$'\t' read -r id bm; do sets+=("$bm=$(part_change "$id")"); done < <(plan_bookmarks)
  while IFS=$'\t' read -r b ch; do
    [[ -n "$b" ]] || continue
    plan_bookmarks | cut -f2 | grep -qx "$b" && continue
    local done_=0
    for m in "${maps[@]+"${maps[@]}"}"; do
      if [[ "${m%%=*}" == "$b" ]]; then
        local pc; pc=$(part_change "${m#*=}")
        [[ -n "$pc" ]] || die "--map $m: unknown part '${m#*=}'"
        sets+=("$b=$pc"); done_=1
      fi
    done
    for m in "${drops[@]+"${drops[@]}"}"; do [[ "$m" == "$b" ]] && done_=2; done
    if [[ $done_ -eq 0 ]]; then
      echo "UNRESOLVED: bookmark '$b' is on the original $(short "$ch") and not in the plan. Pass --map $b=<part> or --drop $b (ask the user)."
      unresolved=1
    fi
  done <"$STATE/bookmarks.tsv"
  [[ $unresolved -eq 0 ]] || exit 1

  local PREV HEADS roots target=""
  PREV=$(parts_revset)
  HEADS=($(changes_in "heads($PREV)"))
  roots=($(changes_in "roots(descendants($ORIG_SET) ~ ($ORIG_SET))"))
  if [[ ${#roots[@]} -gt 0 ]]; then
    if [[ -n "$onto" ]]; then
      target=$(part_change "$onto"); [[ -n "$target" ]] || die "unknown part '$onto'"
    elif [[ ${#HEADS[@]} -eq 1 ]]; then
      target=${HEADS[0]}
    elif [[ $merge -eq 0 ]]; then
      echo "Commits are built on the original and the split has ${#HEADS[@]} heads:"
      for r in "${roots[@]}"; do echo "  $(short "$r")  $(desc_of "$r")"; done
      die "pass --descendants-onto <part> (they lose the other parts' changes) or --merge-descendants (rebase them onto a local merge of all heads); ask the user"
    fi
  fi

  echo "Plan:"
  for m in "${sets[@]+"${sets[@]}"}"; do echo "  bookmark ${m%%=*} -> $(short "${m#*=}") ($(desc_of "${m#*=}"))"; done
  for m in "${drops[@]+"${drops[@]}"}"; do echo "  delete bookmark $m"; done
  for r in "${roots[@]+"${roots[@]}"}"; do
    if [[ -n "$target" ]]; then echo "  rebase $(short "$r") ($(desc_of "$r")) onto $(short "$target")"
    else echo "  rebase $(short "$r") ($(desc_of "$r")) onto a new local merge of the ${#HEADS[@]} heads"; fi
  done
  echo "  abandon the original commit(s): $(wc -l <"$STATE/originals.tsv" | tr -d ' ')"
  echo
  "$(dirname "$0")/mrs.sh" | sed -n '/^bookmark /,$p'
  [[ $dry -eq 0 ]] || { echo "(dry run, nothing changed)"; return; }

  if [[ ${#roots[@]} -gt 0 && -z "$target" ]]; then
    out=$(j new --no-edit "${HEADS[@]}" -m "Merge split parts (local only, do not push)" 2>&1)
    target=$(change_of "$(awk '/^Created new commit/ { print $4; exit }' <<<"$out")")
    [[ -n "$target" ]] || die "could not create merge: $out"
  fi
  for r in "${roots[@]+"${roots[@]}"}"; do j rebase -s "$r" -d "$target" >/dev/null; done
  for m in "${sets[@]+"${sets[@]}"}"; do j bookmark set "${m%%=*}" -r "${m#*=}" --allow-backwards >/dev/null 2>&1; done
  for m in "${drops[@]+"${drops[@]}"}"; do j bookmark delete "$m" >/dev/null 2>&1; done
  if [[ -n "$(j log -r "@ & ($ORIG_SET)" --no-graph -T '"x"')" ]]; then j new "${HEADS[0]}" >/dev/null 2>&1; fi
  j abandon $(cut -f1 "$STATE/originals.tsv") >/dev/null 2>&1

  echo
  echo "Adopted. Rollback: jj op restore $(cat "$STATE/op")"
  for m in "${sets[@]+"${sets[@]}"}"; do
    b=${m%%=*}
    if [[ -n "$(j log -r "remote_bookmarks(exact:\"$b\")" --no-graph -T '"x"' 2>/dev/null)" ]]; then
      echo "  '$b' exists on a remote: pushing it rewrites that branch (force push). Only push if the user asks."
    fi
  done
  rm -rf "$STATE"
}

keep() {
  local id bm
  while IFS=$'\t' read -r id bm; do
    if cut -f1 "$STATE/bookmarks.tsv" | grep -qx "$bm"; then
      die "plan bookmark '$bm' is on the original; 'keep' leaves the original as is. Rename it in the plan (and re-run scaffold.sh) or use adopt"
    fi
  done < <(plan_bookmarks)
  while IFS=$'\t' read -r id bm; do j bookmark set "$bm" -r "$(part_change "$id")" >/dev/null 2>&1; done < <(plan_bookmarks)
  "$(dirname "$0")/mrs.sh" | sed -n '/^bookmark /,$p'
  restore_at
  echo "Kept both: parts are bookmarked, the original is unchanged."
  rm -rf "$STATE"
}

discard() {
  restore_at
  local p; p=$(parts_revset)
  [[ "$p" == "none()" ]] || j abandon "$p" >/dev/null 2>&1
  echo "Discarded the parts. The original is unchanged."
  rm -rf "$STATE"
}

case "${1:-}" in
  adopt) shift; adopt "$@" ;;
  keep) keep ;;
  discard) discard ;;
  *) die "usage: finish.sh adopt [options] | keep | discard" ;;
esac
