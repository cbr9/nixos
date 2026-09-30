---
name: jj-consolidate-stack
description: Consolidate changes across a stack of jj commits so no commit introduces something a later commit removes, reverts, or replaces. Works on a duplicate of the stack, so the original stays untouched until the user decides. Use when asked to clean up, consolidate, flatten intermediate states, fold fixups back, squash fixups into the right commits, "remove churn", or tidy a stack/stacked MRs before review, while keeping the final result identical.
---

# Consolidate a jj Stack

Rewrite a stack so each change appears **once, in its final form, in the
earliest commit where it belongs**. If commit A adds something and a later
commit D removes, reverts, or replaces it, move D's edit into A. Then A adds the
final version directly (or nothing at all), and D no longer touches it.

All work happens on a **duplicate of the stack**. The original commits and
bookmarks stay untouched until the user decides to adopt, keep, or discard the
copy. Read the `jj-vcs` skill for general jj usage.

## Files

Helper scripts live in `~/.config/opencode/skills/jj-consolidate-stack/scripts/`
(called `$S` below). Run them with bash from anywhere inside the repo. State is
kept in `<workspace>/.jj/consolidate-stack/`.

| Script | Purpose |
|---|---|
| `duplicate.sh <top> [base]` | Copy the linear stack `base..top` (base defaults to `trunk()`), save the original → copy mapping and bookmarks, create `consolidate-tmp` on the copy's top, move `@` onto the copy. Refuses if a consolidation is already in progress |
| `churn.sh [--orig]` / `churn.sh <top> [base]` | Commits, files touched by several commits, added lines that don't survive to the top, churn number (original vs copy) |
| `verify.sh [-q]` | Per-commit status (tree `same`/`differs`/abandoned) plus hard checks: original untouched, no conflicts, copy top == original top. Exit 1 on failure |
| `interdiff.sh [--stat\|--git\|paths]` | For each commit, how the copy's change differs from the original's |
| `test-each.sh [--revs R] -- <cmd>` | Run a build/test command on every commit of the copy in a temporary workspace |
| `finish.sh adopt [--map b=rev]... [--dry-run]` / `keep <name>` / `discard` | End the consolidation (see `reference/finishing.md`) |
| `selftest.sh` | Check that the installed jj still behaves the way the skill expects. Run it if a script behaves oddly or after a jj upgrade |

Reference docs next to this file (read them when you reach that step):

- `reference/techniques.md`: how to move changes (absorb, squash, manual edits, renames, dependencies)
- `reference/conflicts.md`: resolving conflicts in the copy
- `reference/finishing.md`: adopt / keep / discard, bookmarks, descendants, messages, pushing

## Rules

1. **Never rewrite the original stack.** Only use change IDs from the "copy"
   column of the mapping. The duplicates have the same descriptions as the
   originals, so never select commits by description.
2. **The copy's top must keep the exact tree of the original top.** You only
   move changes between commits.
3. **Changes only move down the stack.** So every copy commit at or above the
   highest commit you took changes from must stay `same` in `verify.sh`.
4. **Every commit should still make sense on its own.** Check dependencies, and
   use `test-each.sh` when there's a build/test command.
5. **Never open an editor.** Always pass `-u`/`-m` to `jj squash` and `-m` to
   `jj describe`. No `-i`, no `jj split` without paths, no `jj resolve`.
6. **Use `jj abandon --retain-bookmarks`** on the copy. Plain `abandon` deletes
   `consolidate-tmp` if it sits on that commit.
7. **Run `$S/verify.sh` after every rewrite.** If it fails, fix it or `jj undo`
   before doing anything else.
8. When intent is unclear, ask the user with the `question` tool. Don't guess.

## Workflow

### 1. Resume or start

If `$S/verify.sh` reports a consolidation in progress (or `duplicate.sh`
refuses), show the user its output and ask whether to **continue** it or
**discard** it (`$S/finish.sh discard`).

Otherwise, agree on the stack with the user: usually a bookmark, or `@-` when
`@` is an empty working-copy commit. Also ask for a build/test command, if the
project has one. Then:

```bash
$S/duplicate.sh <top> [base]
```

It only supports linear stacks. For merges or branching stacks, stop and ask the
user.

### 2. Analyse

```bash
$S/churn.sh --orig
```

Look at each file and each dropped line it reports:

```bash
jj diff -r <commit> <file>                    # what each commit does to the file
jj file annotate -r consolidate-tmp <file>    # which commit last touched each line
```

Sort every candidate into a group:

| Pattern | Action |
|---|---|
| Added then deleted (file or lines) | Remove from the earlier commit. The later commit no longer mentions it |
| Added then replaced/modified | The earlier commit adds the final version |
| Fix of an earlier commit (typo, bug, review fixup) | Fold into the earlier commit |
| Renamed/moved later | Earlier commit creates it at the final path (see techniques) |
| Genuine, separate evolution (deliberate refactor, a step worth reviewing on its own) | **Ask the user**. It may be meant to stay separate |

Check dependencies: a change can only move into a commit that already has what
it needs. For example, a call to a helper added in C can't go into A. Use the
earliest commit where its dependencies exist, or propose reordering.

### 3. Get the plan approved

Before rewriting anything, show the user a plan and get approval with the
`question` tool:

```
| # | What                               | From      | To        | How     |
|---|------------------------------------|-----------|-----------|---------|
| 1 | foo = 1 -> 42 (config.py)          | D zzut... | A kwlq... | absorb  |
| 2 | scratch.txt added then deleted     | D zzut... | A kwlq... | absorb  |
| 3 | g: add "c"                         | D zzut... | B qxou... | manual  |
| - | h.py refactor (left alone: genuine)| C ...     | -         | -       |
Expected to become empty: D ("Tweak") -> abandon
Messages to update: A (now also sets the final foo value)
```

### 4. Rewrite the copy

Follow `reference/techniques.md`. Work bottom-up, one destination at a time,
and run `$S/verify.sh` after each step. For conflicts, see
`reference/conflicts.md`.

### 5. Clean up and check

- Abandon commits that became empty and only held churn:
  `jj abandon --retain-bookmarks <copy rev>`. Ask before abandoning an empty
  commit with a meaningful description.
- Update messages that no longer match their content (see
  `reference/finishing.md`, "Commit messages").
- Run the checks:

  ```bash
  $S/verify.sh
  $S/churn.sh                  # churn original -> copy
  $S/interdiff.sh --stat       # per-commit before/after, show it to the user
  $S/test-each.sh -- <cmd>     # if there is a build/test command
  ```

### 6. Let the user decide

Show the result (verify table, churn before → after, interdiff summary, test
results). Then ask whether to **adopt**, **keep both**, or **discard**. Run
`$S/finish.sh adopt --dry-run` first so the question can include the bookmark
and rebase plan. Details and edge cases are in `reference/finishing.md`.

### 7. Report

Tell the user:
- what moved from which commit to which,
- which commits were abandoned or re-described,
- what you left alone on purpose and why,
- churn before → after,
- the outcome, and the rollback command (printed by `duplicate.sh` / `finish.sh`).
