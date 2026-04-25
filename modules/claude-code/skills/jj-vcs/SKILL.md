---
name: jj-vcs
description: Jujutsu Version Control workflow for Git-backed Jujutsu repos
---

# Jujutsu Version Control

Comprehensive workflow for Jujutsu-based projects with git integration.

## What I do

- Manage working copy changes in Jujutsu repos
- Help with squashing, rebasing, and pushing commits
- Guide conflict resolution
- Track operations and undo/recover changes
- Work with bookmarks (Git branch equivalents)

## Core Concepts

### Working Copy

The working copy is where files are checked out for you to interact with. Unlike Git:
- **Automatic commit snapshots**: jj automatically creates commits when working copy contents change
- **Implicit file tracking**: Added files are tracked by default; `jj` will auto-track files matching `snapshot.auto-track` config
- **No explicit `git add`**: You don't need to stage files; jj handles this automatically
- **File management**: Use `jj file track` to track untracked files, `jj file untrack` to stop tracking

The working copy itself is an actual commit with a commit ID, identified by `@` in logs and status output.

### Changes vs Commits

A **change** is a stable identifier (like Gerrit's Change-Id) that follows a commit through rewrites:
- When you modify files in a change, the commit hash changes but the **change ID remains the same**
- Change IDs are preferred in commands since they survive rebases
- Commit IDs are the git hashes (40-char hex)

### Identifiers

Each commit has two identifiers:
- **Change ID** (short form, e.g., `kntqzsqt`): Stable ID that survives rewrites
- **Commit ID** (git hash, e.g., `d7439b06`): Current hash, changes on rewrite

Use change IDs in most commands for stability:
```bash
jj new kntqzsqt  # Use change ID instead of commit ID
```

### Bookmarks (Git Branches)

Bookmarks are named pointers to revisions, mapping directly to Git branches:
- Create with: `jj bookmark create <name> -r <rev>`
- Move with: `jj bookmark move <name> -r <rev>`
- List with: `jj bookmark list`
- Track remote bookmarks: `jj bookmark track <name> --remote=origin`

When pushing/fetching with Git remotes:
- Local bookmarks (`main`) map to Git branches
- Remote bookmarks (`main@origin`) track last-seen remote state
- **Tracked bookmarks** stay synchronized with remotes automatically

## Common Commands

### Viewing Status and History

```bash
jj status              # Current working copy status
jj st                  # Short form of jj status
jj diff [file]         # View changes in working copy or specific file
jj diff --summary      # Show list of changed files
jj log                 # Show commit graph (default: local + context)
jj log -r '...'        # Show commits matching revset expression
jj log -r 'main::@'    # Show commits from main to working copy
jj log --all           # Show all commits
```

### Working with Changes

```bash
jj describe            # Edit working copy commit message (opens $EDITOR)
jj describe -m "msg"   # Set message inline
jj new                 # Create new empty commit on top of working copy
jj new <rev>           # Create new commit on top of <rev>
jj edit <rev>          # Resume editing a commit in working copy
jj squash              # Squash working copy into parent commit
jj squash <rev>        # Squash <rev> into its parent
jj squash -i           # Interactive squash (choose which changes to move)
jj commit              # Describe current commit AND create new one (combines describe + new)
```

**Key commands:**
- `jj describe -m "message"` - Gives a new name to the current working copy commit
- `jj new` - Creates a new empty commit on top of the current one
- `jj commit -m "message"` - Does both: describes the current commit and creates a new one
- `jj git push` - Push tracked bookmarks to remote (not `jj push`)

### Advanced Content Changes

```bash
jj diffedit -r <rev>   # Edit contents of a commit without checking it out
jj split               # Split a commit into multiple commits
jj abandon <rev>       # Hide commit and rebase descendants
```

### Bookmarks and Tracking

```bash
jj bookmark list       # List all bookmarks
jj bookmark list --all # Show local and remote bookmarks
jj bookmark track <name> --remote=origin  # Start tracking a remote
jj bookmark untrack <name> --remote=origin # Stop tracking a remote
jj bookmark create <name> -r@  # Create bookmark at working copy
jj bookmark move <name> -r<rev> # Move bookmark to different revision
jj b c <name> -r@      # Shorthand: bookmark create
jj b t <name> --remote=origin  # Shorthand: bookmark track
```

### Rebasing and Conflicts

```bash
jj rebase -d <dest>           # Rebase working copy onto <dest>
jj rebase -s <src> -o <dest>  # Rebase <src> and descendants onto <dest>
jj resolve                     # Use external merge tool to resolve conflicts
jj workspace update-stale      # Update working copy if it becomes stale
```

### Git Integration

```bash
jj git clone <url>           # Clone a Git repo
jj git fetch                 # Fetch from default remote
jj git fetch --remote origin # Fetch from specific remote
jj git push                 # Push tracked bookmarks to remote (not "jj push")
jj git push --bookmark main   # Push specific bookmark

# Move bookmark along with working copy (before pushing)
jj bookmark move --from "heads(::@- & bookmarks())" --to "@-"
# Or use the alias: jj tug
```

### Operation Log (Undo/Redo)

```bash
jj op log                     # Show history of all operations
jj undo                       # Undo the last operation
jj undo <op-hash>           # Undo a specific operation
jj log --at-op=<op-hash>    # View repo state after specific operation
```

## Understanding Output

### Status Output

```
Working copy changes:
M path/to/file.txt
M path/to/another/file.py

Working copy  (@) : ozusxxwu 2d0002f7 (no description set)
Parent commit (@-): mswlpxvr b97b103d main | Previous commit message
```

**Symbols:**
- `M` = Modified file
- `A` = Added file
- `D` = Deleted file
- `(@)` = Current working copy
- `(@-)` = Parent commit
- `×` = Conflicted commit
- `?` = Untracked bookmark
- `??` = Conflicted bookmark
- `*` = Bookmark exists on remote with different target

**Identifiers:**
- First ID (e.g., `ozusxxwu`) = Change ID
- Second ID (e.g., `2d0002f7`) = Commit ID

### Log Output

```
@  mrxqplyk martinvonz@google.com 2023-02-12 15:00:22 aef4df99
│  (empty) (no description set)
○  kntqzsqt martinvonz@google.com 2023-02-12 14:56:59 5d39e19d
│  Say goodbye
◆  orrkosyo octocat@nowhere.com 2012-03-06 15:06:50 master 7fd1a60b
│  (empty) Merge pull request #6
~
```

**Symbols:**
- `@` = Working copy commit
- `○` = Tracked commit
- `◆` = Commit with a bookmark
- `~` = Parent commits not shown (hidden for brevity)
- `×` = Conflicted commit
- `|` or `├─` = Graph connections

## Workflows

### Basic Feature Development

```bash
# Start on a bookmark
jj new main -m "Add feature"

# Make changes
sed -i 's/old/new/' file.txt

# Review before committing more work
jj diff
jj diff file.txt

# When done with this change, start a new one
jj new -m "Add more feature work"

# Or if you made mistakes, undo the last operation
jj undo
```

### Fixing Mistakes

```bash
# Oops, committed to the wrong parent?
jj rebase -d main              # Move working copy to main

# Want to split a commit into two?
jj edit <commit>               # Check out the commit
# Now edit files in working copy
jj split                        # Split into two commits

# Forgot to add something to a commit?
jj edit <commit>               # Check out the commit
# Add the changes in working copy
jj squash                       # Merge back to parent

# Undo the entire last operation
jj undo
```

### Resolving Conflicts

```bash
# After a rebase causes conflicts
jj status                       # See conflicted files

# Option 1: Resolve interactively
jj new <conflicted-commit>      # Create new commit on top
# Edit file.txt to resolve conflicts manually
jj squash                       # Move resolution to conflicted commit

# Option 2: Use external merge tool
jj resolve                      # Opens merge tool for 2-way conflicts

# Option 3: Choose one side
jj restore --from <other-side>  # Take entire version from one side
```

### Working with Git Remotes

```bash
# Clone a repo
jj git clone https://github.com/user/repo

# Fetch updates
jj git fetch

# Push your changes
jj git push

# Push a specific bookmark
jj git push --bookmark feature-branch

# Track a colleague's remote bookmark
jj bookmark track experimental --remote=origin
jj git fetch
jj new experimental             # Work on their branch
```

## Revsets (Selecting Revisions)

The revset language lets you select commits:

```bash
@                    # Working copy
main                 # Bookmark named 'main'
main@origin         # Remote bookmark (last fetched state)
root()              # Root of repository
bookmarks()         # All bookmarks
<rev>-              # Parent of <rev>
<rev>+              # Children of <rev>
::<rev>             # All ancestors of <rev>
<rev>::             # All descendants of <rev>
<rev>::<rev2>       # DAG range: ancestors of <rev2> that are descendants of <rev>
<rev1>..<rev2>      # Range (like Git)
<rev1> | <rev2>     # Union
<rev1> & <rev2>     # Intersection
<rev1> ~ <rev2>     # Difference
```

## Common Patterns

### Amend Working Copy Before Committing

```bash
jj describe -m "Initial work"
# Make edits
jj diff              # Review
# Edits applied automatically on next jj command
jj new               # When satisfied, create new commit
```

### Move Changes Between Commits

```bash
# Move some but not all changes
jj squash -i <source>   # Interactive: choose which hunks to move

# Move all changes
jj squash <source>      # Move everything to parent
```

### Keep Working Directory Clean

```bash
# Track files properly
jj file track <path>    # Start tracking untracked file

# Ignore files
# Add to .gitignore, then:
jj file untrack <path>  # Stop tracking after gitignoring
```

## Stale Working Copy

If your working copy becomes stale (operations happened in another workspace):

```bash
jj workspace update-stale
```

This can happen when:
- Another workspace modified your working-copy commit
- An operation failed midway
- Storage backend lost operation history

## Configuration Tips

### Set Default Editor

```bash
jj config set --user ui.editor "vim"
```

### Set Default Diff Editor

```bash
jj config set --user ui.diff-editor "meld"
```

### Auto-track Bookmarks from Remote

```bash
jj config set --user remotes.origin.auto-track-bookmarks "*"
```

## Differences from Git

| Concept | Git | Jujutsu |
|---------|-----|---------|
| Staging | `git add` required | Automatic tracking |
| Commits | Manual with `commit` | Auto-snapshot on operations |
| Branch tracking | Must configure upstream | Automatic with bookmarks |
| Amending | `git commit --amend` | `jj squash` (much more powerful) |
| Undoing | Limited history | `jj op log` + `jj undo` |
| Conflicts | Halt workflow | Continue working, resolve later |
| Working copy | Not a commit | Actual commit with ID |
| Push to remote | `git push` | `jj git push` |

## Tips & Best Practices

- **Use change IDs, not commit IDs**: Change IDs survive rebases, making them safer for commands
- **Leverage auto-snapshot**: You don't need `git add`; just edit and jj handles it
- **Squash interactively**: `jj squash -i` is more powerful than Git's interactive rebase
- **Embrace undo**: `jj undo` can recover almost anything; don't be afraid to experiment
- **Bookmark tracking**: Track remote bookmarks to auto-import colleague's branches
- **Review before moving on**: Use `jj diff` to review changes before `jj new`
- **Use revsets**: They're powerful for selecting multiple commits
- **Conflict resolution**: Resolve conflicts after rebasing rather than blocking on them

## Resources

- **Official Docs**: https://jj-vcs.github.io/jj/latest/
- **GitHub Repo**: https://github.com/jj-vcs/jj
- **Git Command Comparison**: https://jj-vcs.github.io/jj/latest/git-command-table/
- **For Git Experts**: https://jj-vcs.github.io/jj/latest/git-experts/
