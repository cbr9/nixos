# Building the parts

Part change IDs are printed by `scaffold.sh` and shown in `verify.sh`'s table.
`<source>` is the source top's change ID, printed by `start.sh`. Fill parts
**bottom-up** (parents before children). Hunk lists are relative to what the
part already has, including what it inherited from its parents.

## Whole files

```bash
jj edit <part>
jj restore --from <source> <path> [<path>...]     # file(s) exactly as in the source
```

This also works for deletions: restoring a path that doesn't exist in the
source deletes it. For renames, restore **both** the old and the new path in the
same part.

## Part of a file

```bash
jj edit <part>
$S/hunks.sh list <path>              # numbered hunks the part doesn't have yet
$S/hunks.sh list <path> --full       # without truncating long hunks
$S/hunks.sh apply <path> 2,4-5       # or: all
```

- Numbers are relative to the current working copy and **change after every
  apply**. Always `list` again before the next `apply`.
- Hunks have zero context lines, but changes on neighbouring lines are merged
  into one hunk. To take only part of such a hunk, edit the file by hand. Copy
  the lines you need from `jj file show -r <source> <path>`.
- `apply` always leaves a trailing newline. If the source file has none, use
  `jj restore` in the topmost part that touches the file.
- Binary files and deletions can't be split into hunks. `hunks.sh` refuses them
  and prints the `jj restore` / `rm` command to use instead.

## Intermediate versions

When a lower part needs a version of some code that never existed in the source
(a stub, a smaller signature, a prep function without its later additions),
edit the file by hand in that part. The child part then gets the final version
with `hunks.sh apply` or `jj restore --from <source>`. Its hunk list is
relative to the parent's intermediate version.

## Checking as you go

Run `$S/verify.sh` after each part:

- **exit 2**: still incomplete. The list at the bottom shows files not yet in
  any part.
- **exit 1**: something is broken. Fix it before continuing:
  - *original rewritten*: `jj undo` (you edited while `@` was an original),
  - *part CONFLICT*: see "Conflicts" below,
  - *sibling parts conflict with each other*: they overlap. Stack one on the
    other, or move the overlapping hunk into one of them,
  - *commit that is not a part*: a stray `jj new`. Abandon it or squash it into
    a part.

## Changing the plan

- Edit the plan file and re-run `$S/scaffold.sh <plan.tsv>`. New parts are
  created, and existing ones are kept.
- Move a part to a different parent with `jj rebase -s <part> -d <new parent>`,
  then update the plan's parent column to match (`scaffold.sh` warns about
  mismatches).
- Drop a part with `jj abandon <part>` and delete its line from the plan. Its
  changes become "not yet in any part" again. Its children keep their own
  changes.
- Move changes between parts: `jj squash -u --from <part> --into <other part>
  <paths>` for whole files, or remove them by hand in one part and apply them in
  the other.

## Conflicts

Filling a part after its children already have content can make the children
conflict. That's why filling goes bottom-up. If a part does conflict:

```bash
jj edit <conflicted part>
cat <path>                         # shows conflict markers
# edit the file to the intended content for this part, remove all markers
$S/verify.sh
```

If the part is the topmost one touching `<path>` and should end up with the
source's version, `jj restore --from <source> <path>` resolves it directly.
When it gets messy, `jj op log` / `jj op restore <op>` go back to any earlier
step, and `$S/finish.sh discard` starts over.

## Commit messages

Each part needs a proper message: a subject saying what the part does and why,
plus a short body when that isn't obvious.

```bash
jj describe -r <part> -m "Fix division by zero in div()

div() raised ZeroDivisionError for b == 0; return None instead,
matching the other helpers.

Fixes ABC-123"
```

Trailers from the original messages (see `.jj/split-commit/messages.txt`)
go to the part they belong to. `Fixes ABC-123` goes with the fix,
`Co-authored-by:` goes with the parts that person wrote (ask the user if
unsure). Don't drop trailers.
