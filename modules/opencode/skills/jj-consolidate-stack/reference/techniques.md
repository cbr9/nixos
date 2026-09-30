# Moving changes within the copy

`A`, `B`, `C`, `D` always mean **copy** change IDs from the mapping printed by
`duplicate.sh` (or the `copy` column of `verify.sh`). Work bottom-up, one
destination commit at a time. Run `$S/verify.sh` after each step.

Try these techniques in order, from most automatic to most manual.

## a) `jj absorb`: automatic, hunk by hunk (try first)

`absorb` sends each hunk of the source to the ancestor that last changed those
lines. That is exactly the "A introduced it, D changes it" case. It also handles
files that were added and later deleted.

```bash
jj absorb --from <D> --into '<A>::<D>-'          # limit destinations to the copy
jj absorb --from <D> --into '<A>::<D>-' <paths>  # or only some files
jj op show -p                                     # check exactly what moved
```

- Always pass `--into`. Without it, absorb may route hunks into commits below
  the stack.
- **Check `jj diff -r <D> --summary` for renames (`R {old => new}`) first, and
  keep them out of absorb.** Absorb only moves the *deletion* of the old path,
  so "A adds x.py, D renames it" becomes "A is empty, D adds y.py". That's the
  opposite of what you want. Exclude renamed paths with a fileset, e.g.
  `jj absorb --from <D> --into '<A>::<D>-' '~x.py & ~y.py'`, and handle them
  with (d).
- To send hunks only to one commit, use `--into <A>`.
- Hunks it can't place unambiguously (e.g. pure additions next to older code)
  stay in D. Use (b) or (c) for them.
- If it moved something it shouldn't have (e.g. a genuine refactor), `jj undo`
  and restrict it with paths or a narrower `--into`.

## b) `jj squash` with paths: whole files

Use this when all of a file's later changes belong in an earlier commit:

```bash
jj squash -u --from <D> --into <A> <path> [<path>...]
```

`-u` keeps A's description. If D ends up empty it is abandoned, and bookmarks on
it move to its parent.

## c) Edit the earlier commit directly: partial hunks

Use this when only part of a file should move and absorb didn't do it. Put the
earlier commit into its **target state** and let jj rebase the rest:

```bash
jj new <A>            # empty child of the copy of A, no description
# edit the files so they contain the final form of the change. Take the final
# text from `jj file show -r consolidate-tmp <path>`
jj squash -u          # fold into A. Descendants in the copy are rebased
jj new consolidate-tmp  # move @ back to the top of the copy
```

When D is rebased onto the new A, its old → final edit matches what A now
already has. The 3-way merge sees the same change on both sides, so D simply
stops touching those lines. To remove something A added and D deletes, delete
it in the `jj new <A>` child the same way.

If this leaves a conflict, see `conflicts.md`.

## d) Renames and moved files

`absorb` mishandles renames (see (a)), and squashing only the new path leaves
the old file behind. If A adds `x.py` and D renames it to `y.py` (possibly also editing
it), pass **both paths** so the delete and the add move together:

```bash
jj diff -r <D> --summary          # shows R {x.py => y.py} or D x.py + A y.py
jj squash -u --from <D> --into <A> x.py y.py
```

Now A creates `y.py` directly. If B or C edited `x.py` in between, they now
conflict (the file they edit no longer exists at that point). In that case
either move the rename down to A and apply B's/C's edits to `y.py` (resolve as
in `conflicts.md`), or leave the rename in D and tell the user.

The same applies to moved directories: pass the old and new paths (or a fileset
covering both, e.g. `'old/ | new/'`).

## e) A commit that is only churn

If D exactly reverts A, or a commit only contains fixups, move everything with
(a) or (b). The emptied commit is abandoned by `squash`. Otherwise, use
`jj abandon --retain-bookmarks <rev>`.

## Dependencies

A hunk from D can only go into A if A (plus its ancestors) already has
everything the hunk refers to. If D replaces A's code with a call to a helper
added in C, don't move the hunk into A. Either:

- move it into **the earliest commit where its dependencies exist** (C), or
- ask the user whether to reorder the copy first:
  `jj rebase -r <C> --before <A>` (on the copy only), then run `verify.sh`.

`$S/test-each.sh -- <build/test cmd>` catches dependency mistakes that aren't
visible in the diff.

## Checking progress

```bash
$S/verify.sh                 # "differs" is expected only below the highest source commit
$S/churn.sh                  # remaining churn in the copy, and original -> copy number
$S/interdiff.sh <path>       # how each commit's change to <path> changed
```
