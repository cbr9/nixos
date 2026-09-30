# Finishing a split

`verify.sh` must be OK (exit 0) before adopting. Show the user the verify
table, `test-each.sh` results and `mrs.sh`. Then run
`$S/finish.sh adopt --dry-run` and ask with the `question` tool, including the
dry-run plan in the question.

## Adopt: the parts replace the original

```bash
$S/finish.sh adopt [--map <bookmark>=<part>]... [--drop <bookmark>]...
                   [--descendants-onto <part> | --merge-descendants]
```

It will:

1. create the plan's bookmarks on the parts. A plan bookmark may reuse the name
   of a bookmark on the original, which then moves to that part (this is how an
   existing MR continues with the main part),
2. require a decision for every **other** bookmark on the originals:
   `--map b=<part id>` moves it, `--drop b` deletes it. Ask the user, since
   these usually back MRs,
3. rebase commits built on the original (WIP, `@`):
   - with a single head part: onto that head,
   - with several heads, you must choose. Ask the user:
     - `--merge-descendants` puts them on a new local merge of all heads. The
       WIP keeps exactly the content it had. The merge is local only, so don't
       push it,
     - `--descendants-onto <part>` puts them on one part. They lose the other
       parts' changes, which is fine if they don't need them,
4. abandon the original commit(s) and remove the state,
5. print the rollback command and which bookmarks exist on a remote.

## Keep both

```bash
$S/finish.sh keep
```

Creates the plan's bookmarks on the parts and leaves the original as it is. It
refuses if the plan reuses a bookmark name from the original. Rename it in the
plan and re-run `scaffold.sh` first.

## Discard

```bash
$S/finish.sh discard
```

Abandons the parts, returns `@` to where it was, and removes the state. The
original stays as it was.

## Pushing and MRs

Never push or create MRs unless the user asks. When they do:

- `$S/mrs.sh` (run before `finish.sh`, or use the table `finish.sh` prints)
  gives, per bookmark, the **target branch** of its MR: a parent part's
  bookmark for stacked parts, or the base branch for parts on the base.
- Moving a bookmark that already exists on a remote rewrites that branch. Say
  so before running `jj git push --bookmark <b>`.
- Create MRs with the `glab` skill (`--target-branch` from the table), or
  with the `glab-stack` skill for stacked parts. For an MR that continues on a
  reused bookmark, update its description to explain the split.
- Merge order: siblings on the base can merge in any order. Stacked MRs merge
  bottom-up, and after each merge the next MR is retargeted to the base branch.

## Rollback

`start.sh` and `finish.sh adopt` print `jj op restore <op>`. It returns the
whole repo to its state from before the split, and also undoes any unrelated
jj operations since then, so warn the user before running it.
