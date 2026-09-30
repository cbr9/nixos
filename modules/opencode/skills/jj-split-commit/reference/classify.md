# Classifying changes and planning parts

## Categories

Assign every hunk of the source to one purpose. Typical categories, roughly in
the order they should sit in the tree (lower = closer to the base):

| Category | What | Where |
|---|---|---|
| **Mechanical / formatting** | Whitespace, import sorting, formatter runs, pure renames with no behaviour change | Own part, directly on the base, bottom-most. Easy to review ("no logic changes") |
| **Prep / refactor** | Extracted helpers, moved code, new interfaces or types, plumbing, with no behaviour change | On the base. Features stack on top of it |
| **Bug fix** | Fixes behaviour that already exists on the base | Directly on the base as a **sibling**, so it can be reviewed and merged first, on its own |
| **Dependencies / build / config** | Version bumps, new packages, CI, feature flags | On the base, or in the part that needs them. **Lockfiles always go with their manifest change** |
| **Feature** | New behaviour | On top of its prep. Independent features are siblings |
| **Tests** | Tests for the code above | **In the same part as the code they test.** Tests for behaviour already on the base (characterisation tests) can go in prep |
| **Docs** | Docs for a feature, or unrelated docs fixes | With the feature, or as its own sibling if unrelated |
| **Generated files** | Codegen output, snapshots, migrations generated from models | With the source change that generates them |

Watch for changes that aren't what they look like:

- A "fix" to code that only the source itself introduces isn't a separate bug
  fix. It belongs in the part that introduces that code.
- A "refactor" that changes behaviour belongs with the behaviour it changes, or
  should be pointed out to the user.
- Debug leftovers, commented-out code, or unrelated experiments: point them out
  to the user. The parts must reproduce the source exactly, so they can't just
  be dropped. The user can remove them from the source first (then start again)
  or accept them in a part.

## Dependencies

A part may only use what its ancestors (and the base) provide. Check for:

- **symbols**: new functions, classes, types, constants. `grep` for their names
  in the other hunks to find users,
- **imports/modules**: new files, new exports, changed module paths,
- **signatures**: callers of a changed signature must be in the same part or
  above it,
- **data**: migrations before the code that uses the new schema, config keys and
  feature flags before their readers,
- **build**: a new dependency before the code that imports it.

If A needs B, then B is an ancestor of A. If A and B need nothing from each
other, make them siblings. If they are logically independent but touch the same
lines (e.g. adjacent edits in the same function), they can't be siblings. Stack
one on the other (the fix below the feature), or merge them into one part.

Sometimes a prep part needs an **intermediate version** of some code that never
existed in the source. For example, prep adds `fmt(s)`, the feature later adds
a parameter, and prep can't contain the feature's call sites. That's fine: write
the intermediate version by hand in the prep part (see `building.md`). The
child part then gets the final version.

## Structure and size

- Prefer a **tree** over one long stack. Only stack when there's a real
  dependency, since siblings can be reviewed and merged independently.
- Bug fixes go first. They're the easiest to review and the most valuable to
  merge early.
- Aim for parts a reviewer can read in one sitting (a few hundred changed lines)
  with a message that fits one sentence. Don't split below a meaningful unit: a
  function and its test belong together.
- Every part with its own MR gets a bookmark. Parts with bookmark `-` go into
  the MR of their nearest bookmarked descendant. Use that for a small prep
  commit that only one feature needs, where the user wants one MR with two
  commits.
- If the source had a bookmark with an open MR, ask the user which part should
  inherit it (usually the main feature). Put that bookmark name in the plan.

## Plan format

```
# id	parent	bookmark	title
fmt	base	-	Run formatter on app/
fix	base	fix-div	Fix division by zero
prep	fmt	prep-util	Add util.fmt
feat	prep	greet-fmt	Strip names in greet
```

Fields are separated by **tabs**. Parents must appear before their children.
`base` is the source's parent.
