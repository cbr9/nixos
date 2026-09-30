# Resolving conflicts in the copy

`$S/verify.sh` lists conflicted commits. `jj resolve` needs an interactive
tool, so resolve by restoring or editing files instead.

## 1. First question: do you even want this move?

Conflicts usually mean the moved change overlaps with something in between.
`jj undo` and choosing a different destination, a smaller set of paths, or
leaving the change where it was is often the right call. Ask the user if the
move is worth a manual resolution.

## 2. Commits at or above the source: restore from the original

Changes only move **down** the stack. So a copy commit at or above the commit
you took changes from must end up with **exactly the same tree as its
original**. If such a commit conflicts, the resolution is known:

```bash
jj restore --from <original rev> --into <copy rev>             # whole tree
jj restore --from <original rev> --into <copy rev> <paths>     # only the conflicted paths
```

The original rev is the change ID from the "original" column of the mapping.
Afterwards `verify.sh` should show that commit as `same`.

## 3. Commits between destination and source: edit the file

For a commit strictly between the destination (A) and the source (D), the right
content is "the original commit's version plus the moved change". Resolve it by
hand:

```bash
jj new <conflicted copy rev>
cat <path>                    # the working copy shows the conflict markers
```

Edit `<path>` in the working copy to the resolved content, removing all
markers. With jj's default "diff" marker style, a `%%%%%%%` section is a diff to
apply to the `+++++++` snapshot. Useful references:

```bash
jj file show -r <original of this commit> <path>   # what it looked like before the move
jj file show -r consolidate-tmp <path>             # the final content
jj diff -r <original of this commit> <path>        # what this commit intends to change
```

Then fold the resolution in and continue:

```bash
jj squash -u                  # into the conflicted commit; descendants rebase
jj new consolidate-tmp
$S/verify.sh
```

Descendants may conflict again after this. Resolve bottom-up, one commit at a
time.

## 4. If it gets messy

`jj op log` shows every step, and `jj op restore <op>` returns to any of them.
`$S/finish.sh discard` drops the whole copy, and the original is still
untouched.
