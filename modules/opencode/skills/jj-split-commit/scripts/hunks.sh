#!/usr/bin/env bash
# Pick individual hunks of a file without an interactive diff editor.
#
# Hunks are the zero-context differences (jj diff --context 0) between the file in the
# working copy and the file in the target revision (default: the source being
# split). Applying hunks rewrites the working-copy file, so run it while @ is the
# part being filled (jj edit <part>).
#
# Usage:
#   hunks.sh list  <path> [--to REV] [--full]    numbered hunks still missing from the working copy
#   hunks.sh apply <path> <sel> [--to REV]       apply hunks, e.g. 1,3-5 or all
#   hunks.sh count <path> [--from REV] [--to REV]
#
# Notes: the file always ends with a newline after apply. Binary files and
# deletions can't be split: use `jj restore --from <source> <path>` or `rm <path>`.
source "$(dirname "$0")/lib.sh"
require_state

CMD=${1:-}; shift || true
[[ -n "$CMD" && $# -ge 1 ]] || die "usage: hunks.sh list|apply|count <path> ..."
P=$1; shift
SEL=""
if [[ "$CMD" == apply ]]; then [[ $# -ge 1 ]] || die "usage: hunks.sh apply <path> <sel>"; SEL=$1; shift; fi
TO=$SOURCE FROM="" FULL=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --to) TO=$2; shift 2 ;;
    --from) FROM=$2; shift 2 ;;
    --full) FULL=1; shift ;;
    *) die "unknown option $1" ;;
  esac
done

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
OLD=$TMP/old NEW=$TMP/new
if [[ -n "$FROM" ]]; then
  j file show -r "$FROM" "$(fs "$P")" >"$OLD" 2>/dev/null || : >"$OLD"
elif [[ -f "$P" ]]; then
  cat "$P" >"$OLD"
else
  : >"$OLD"
fi
if ! j file show -r "$TO" "$(fs "$P")" >"$NEW" 2>/dev/null; then
  [[ "$CMD" == count ]] && { echo 1; exit 0; }
  echo "$P does not exist in the target: include the deletion with: rm '$P'   (or jj restore --from $(short "$TO") '$P')"
  exit 3
fi
has_nul() { ! LC_ALL=C tr -d '\000' <"$1" | cmp -s - "$1"; }
if has_nul "$OLD" || has_nul "$NEW"; then
  [[ "$CMD" == count ]] && { echo 1; exit 0; }
  echo "$P is binary: take it whole with: jj restore --from $(short "$TO") '$P'"
  exit 3
fi

# jj's own zero-context diff: standard hunk headers (e.g. -0,0 for an insertion
# at the top), unlike Apple's diff. Without --from, jj snapshots the working copy
# first, so @ is the file on disk.
hunk_diff() { j diff --from "${FROM:-@}" --to "$TO" --git --context 0 "$(fs "$P")"; }
hunk_diff >"$TMP/d"
NH=$(grep -c '^@@' "$TMP/d" || true)

case "$CMD" in
  count) echo "$NH" ;;

  list)
    if [[ $NH -eq 0 ]]; then echo "$P: nothing left to apply"; exit 0; fi
    echo "$P: $NH hunk(s) not yet in the working copy"
    awk -v full="$FULL" '
      /^@@/ {
        h++; shown = 0; more = 0
        match($0, /-[0-9]+(,[0-9]+)?/); o = substr($0, RSTART + 1, RLENGTH - 1)
        match($0, /\+[0-9]+(,[0-9]+)?/); n = substr($0, RSTART + 1, RLENGTH - 1)
        if (h > 1 && pending) printf "      ... (%d more lines)\n", pending
        pending = 0
        printf "#%d  (old %s, new %s)\n", h, o, n
        next
      }
      h == 0 { next }
      /^\\/ { next }
      { if (full || shown < 12) { print "    " $0; shown++ } else pending++ }
      END { if (pending) printf "      ... (%d more lines)\n", pending }' "$TMP/d"
    ;;

  apply)
    [[ $NH -gt 0 ]] || { echo "$P: nothing left to apply"; exit 0; }
    if [[ "$SEL" == all ]]; then SEL="1-$NH"; fi
    WANT=" "
    IFS=',' read -ra parts <<<"$SEL"
    for s in "${parts[@]}"; do
      if [[ "$s" =~ ^([0-9]+)-([0-9]+)$ ]]; then
        for ((k = BASH_REMATCH[1]; k <= BASH_REMATCH[2]; k++)); do WANT+="$k "; done
      elif [[ "$s" =~ ^[0-9]+$ ]]; then
        WANT+="$s "
      else
        die "bad selection '$s' (use e.g. 1,3-5 or all)"
      fi
    done
    for k in $WANT; do [[ $k -ge 1 && $k -le $NH ]] || die "hunk $k out of range (1-$NH)"; done

    awk -v want="$WANT" '
      BEGIN { split(want, w, " "); for (i in w) sel[w[i]] = 1 }
      FNR == NR {
        if (/^@@/) {
          h++
          match($0, /-[0-9]+(,[0-9]+)?/); spec = substr($0, RSTART + 1, RLENGTH - 1)
          c = split(spec, ab, ","); start[h] = ab[1] + 0; len[h] = (c > 1) ? ab[2] + 0 : 1
          nl[h] = 0; next
        }
        if (h && /^\+/) { nl[h]++; txt[h, nl[h]] = substr($0, 2) }
        next
      }
      function emit(k,   m) { for (m = 1; m <= nl[k]; m++) print txt[k, m] }
      {
        i = FNR
        for (k = 1; k <= h; k++) if (len[k] == 0 && start[k] == i - 1 && (k in sel)) emit(k)
        if (skip_to >= i) next
        for (k = 1; k <= h; k++) if (len[k] > 0 && start[k] == i && (k in sel)) {
          emit(k); skip_to = i + len[k] - 1; next
        }
        print
      }
      END {
        n = (FNR == NR) ? 0 : FNR
        for (k = 1; k <= h; k++) if (len[k] == 0 && start[k] == n && (k in sel)) emit(k)
      }' "$TMP/d" "$OLD" >"$TMP/out"

    mkdir -p "$(dirname "$P")"
    if [[ -f "$P" ]]; then cat "$TMP/out" >"$P"; else cp "$TMP/out" "$P"; fi
    left=$(hunk_diff | grep -c '^@@' || true)
    echo "$P: applied hunk(s) $SEL; $left hunk(s) left"
    ;;

  *) die "unknown command $CMD" ;;
esac
