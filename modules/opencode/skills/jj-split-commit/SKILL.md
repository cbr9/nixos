---
name: jj-split-commit
description: Split a big jj commit (or a range of messy commits) into atomic parts such as prep/refactor, bug fixes, and features, arranged by their dependencies, so each part can be reviewed as its own MR. Builds the parts next to the original, which stays untouched until the user adopts the result. Use when asked to split a commit, break up a large change, separate fixes from features, or prepare atomic/stacked MRs.
---

# Split a jj Commit into Atomic Parts

Take one commit, or a linear range treated as one combined change (the
**source**), and rebuild its changes as several **parts**. Each part is a commit
with one purpose: a prep refactor, a bug fix, a feature, and so on. Parts are
arranged by dependency:

- independent parts are **siblings** on the base (separate MRs that can be
  reviewed and merged in parallel),
- dependent parts are **stacked** on what they need (stacked MRs).

The source stays untouched while you work. Parts are built as new commits on
the source's parent. The user then adopts, keeps, or discards them.

Read the `jj-vcs` skill for general jj usage.

## Files

Scripts live in `~/.config/opencode/skills/jj-split-commit/scripts/` (called
`$S` below). Run them from anywhere in the repo. State is kept in
`<workspace>/.jj/split-commit/`.

| Script | Purpose |
|---|---|
| `start.sh <rev>` / `start.sh <top> <base>` | Start splitting commit `<rev>`, or the range `base..top`. Nothing is rewritten. Refuses if a split is already in progress. Runs `analyze.sh` |
| `analyze.sh` | Original commits and messages, bookmarks, per-file status, size and hunk count |
| `scaffold.sh <plan.tsv>` | Create empty part commits from the plan. Re-run after editing the plan |
| `hunks.sh list\|apply <path> ...` | Pick individual hunks of a file into the part being filled, without an editor |
| `verify.sh [-q]` | Parts table + checks. Exit 0 = complete, 2 = not yet complete, 1 = broken |
| `mrs.sh` | Graph and MR table: bookmark → target branch, and which parts each MR contains |
| `test-each.sh -- <cmd>` | Run a build/test command on every part in a temporary workspace |
| `finish.sh adopt\|keep\|discard` | End the split (see `reference/finishing.md`) |
| `selftest.sh` | Check that the installed jj still behaves as expected. Run it if a script behaves oddly or after a jj upgrade |

Reference docs (read them when you reach that step):

- `reference/classify.md`: categories, ordering, dependency rules, sizing
- `reference/building.md`: filling parts, partial files, plan changes, conflicts, messages
- `reference/finishing.md`: adopt / keep / discard, bookmarks, descendants, MRs

## Rules

1. **Never rewrite the originals.** Never edit files while `@` is an original
   commit (`verify.sh` warns). Only rewrite part commits.
2. **Taken together, the parts must reproduce the source exactly.** All part
   heads merged must equal the source. Nothing may be lost or added.
3. **Each part has one purpose and works on its own.** Its ancestors must
   contain everything it uses. Check with `test-each.sh` when there's a
   build/test command.
4. **Siblings must not overlap.** If two independent parts change the same
   lines, stack one on the other or move the overlap into one part.
5. **Never open an editor.** Use `-m` with `jj describe`/`jj new`. No `-i`, no
   `jj split` without paths, no `jj resolve`.
6. **Ask the user** (with the `question` tool) whenever a grouping or
   dependency is unclear.

## Workflow

### 1. Resume or start

If `$S/verify.sh` shows a split in progress (or `start.sh` refuses), show the
user its output and ask whether to **continue** or **discard**
(`$S/finish.sh discard`).

Otherwise, agree with the user on the source (a commit, or `top` + `base` for a
range) and ask for a build/test command. Then:

```bash
$S/start.sh <rev>              # or: $S/start.sh <top> <base>
```

### 2. Analyse and classify

Read the whole change and the original messages:

```bash
jj diff --from <base> --to <source> --git      # ids printed by start.sh
cat <workspace>/.jj/split-commit/messages.txt
$S/hunks.sh count <path> --from <base>         # per-file hunk count (also in analyze.sh)
```

Assign every hunk to a purpose and work out the dependencies between them, as
described in `reference/classify.md`.

### 3. Get the plan approved

Show the user the proposed parts before creating anything: a tree of parts
with bookmarks, and which files or hunks go into each one. Get approval with
the `question` tool. Example:

```
base (main)
├── fix       fix-div    Fix division by zero        app.py: div() check
└── prep      prep-util  Add util.fmt                util.py (new)
    └── feat  greet-fmt  Strip names in greet        app.py: import + greet(); test_app.py
```

Then write the plan as TSV (tab-separated, `#` comments) and scaffold it:

```
# id	parent	bookmark	title
fix	base	fix-div	Fix division by zero
prep	base	prep-util	Add util.fmt
feat	prep	greet-fmt	Strip names in greet
```

```bash
$S/scaffold.sh <plan.tsv>
$S/mrs.sh                      # check the MR layout (targets, no orphaned parts)
```

A part with bookmark `-` is reviewed in the MR of its nearest bookmarked
descendant.

### 4. Fill the parts

Work bottom-up (parents before children). Follow `reference/building.md`:

```bash
jj edit <part>
jj restore --from <source> <whole files>
$S/hunks.sh list <path>                     # numbered hunks still missing in this part
$S/hunks.sh apply <path> 1,3                # take some of them
$S/verify.sh                                # exit 2 while incomplete is fine; exit 1 = fix now
```

### 5. Check and polish

```bash
$S/verify.sh                 # must be OK (exit 0)
$S/test-each.sh -- <cmd>     # every part builds/tests on its own
$S/mrs.sh
```

Write a full commit message for every part with `jj describe -r <part> -m "..."`.
Carry over trailers from the original messages, each to the part it belongs to
(see `reference/building.md`).

### 6. Let the user decide

Show the verify table, the test results and `mrs.sh`. Run
`$S/finish.sh adopt --dry-run` and ask whether to **adopt** (the parts replace
the original), **keep both**, or **discard**. See `reference/finishing.md`,
including what to do with bookmarks and commits built on the original.

Pushing and creating MRs only happens if the user asks. For that, use the
`glab` / `glab-stack` skills with the targets from `mrs.sh`.

### 7. Report

Tell the user: the parts (tree, bookmarks, MR targets, size), anything that was
hard to separate and how you handled it, test results, the outcome, and the
rollback command printed by `start.sh` / `finish.sh`.
