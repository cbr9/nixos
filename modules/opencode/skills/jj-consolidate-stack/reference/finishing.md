# Finishing a consolidation

## Commit messages

When a commit's content changed (it absorbed changes, or lost them), propose a
new message and ask the user before applying it. Always keep trailers intact
(`Co-authored-by:`, `Signed-off-by:`, `Change-Id:`, Linear refs like
`Fixes ABC-123`, etc.):

```bash
jj log -r <copy rev> --no-graph -T description   # full current message, including trailers
jj describe -r <copy rev> -m "<new subject>

<body>

<unchanged trailers>"
```

When a commit is abandoned because its content moved elsewhere, carry over any
trailers from it that still apply (e.g. a `Fixes ABC-123` whose fix now lives
in A) into the destination's message.

## Deciding

Show the user the `verify.sh` table, churn before → after, the `interdiff.sh
--stat` summary and `test-each.sh` results. Then run:

```bash
$S/finish.sh adopt --dry-run
```

and ask with the `question` tool, including the dry-run plan in the question:

### Adopt: the copy replaces the original

```bash
$S/finish.sh adopt [--map <bookmark>=<rev>]...
```

It will:
1. run `verify.sh` and refuse if it fails,
2. move **every** bookmark that was on the original stack to its copy (stacked
   MRs keep one bookmark per commit),
3. rebase commits built on top of the original stack (WIP, `@`) onto the matching
   copy commit,
4. abandon the original commits, delete `consolidate-tmp`, remove the state,
5. print the rollback command and which bookmarks exist on a remote.

**Bookmarks whose copy was abandoned** make `adopt` stop and print a
suggestion (the nearest copy below it). Ask the user where each one should go,
since it usually backs an MR. Then pass `--map <bookmark>=<copy rev>`. If the
MR should be closed instead, say so to the user. Don't delete bookmarks on your
own.

**Pushing** is never automatic. Moving a bookmark that exists on a remote means
a force push. Only push if the user asks: `jj git push --bookmark <b>` (or
`jj git push --tracked`). For stacked MRs, mention that MR targets may need
updating if a bookmark in the middle of the stack disappeared or moved (see the
`glab-stack` / `glab` skills).

### Keep both

```bash
$S/finish.sh keep <bookmark-name>
```

Renames `consolidate-tmp`, returns `@` to where it was, and prints the mapping.
The original stays as it was. Useful for reviewing the copy later or pushing it
as a separate branch.

### Discard

```bash
$S/finish.sh discard
```

Returns `@` to where it was, abandons the copy, removes the state. The original
stays as it was.

## Rollback

`duplicate.sh` and `finish.sh adopt` print `jj op restore <op>`, which returns
the whole repo to the state from before the consolidation started. It also
undoes any unrelated jj operations made since then, so warn the user before
running it.
