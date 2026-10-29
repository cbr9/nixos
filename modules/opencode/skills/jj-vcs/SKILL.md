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

## Agent Workflow

When starting a new task, always follow this pattern:

1. **Before starting a new task**: create a dedicated workspace for it with `jj-ws-add`, never with `jj workspace add` directly
   ```bash
   jj-ws-add <workspace-name>   # prints <repo>/.ws/<workspace-name>
   ```
   This keeps the task isolated from other work, like `git worktree`, and records your session as the workspace's owner. Then move your session into the printed directory with `tools.opencode.session_move` through `execute` (see the Agent Workflow in your instructions). Skip the workspace creation and the move when your session already runs inside a dedicated workspace for this task: a move invalidates the prompt cache. Subagents work in the parent's workspace and do not create their own.

2. **Before making any set of changes**: create a new empty commit describing what you're about to do
   ```bash
   jj new -m "description of what you're about to do"
   ```

3. **Make the changes** (edit files, etc.)

4. **When that set of changes is complete**: create another new empty commit for the next set
   ```bash
   jj new -m "description of next set of changes"
   ```

Each logical unit of work should be its own commit. Never accumulate unrelated changes in the same commit.

## Core Concepts

### Working Copy

The working copy is where files are checked out for you to interact with. Unlike Git:
- **Automatic commit snapshots**: jj automatically creates commits when working copy contents change
- **Implicit file tracking**: Added files are tracked by default; `jj` will auto-track files matching `snapshot.auto-track` config
- **No explicit `git add`**: You don't need to stage files; jj handles this automatically
- **File management**: Use `jj file track`/`jj file untrack` to manage tracked files; see File Operations section for full `jj file` subcommands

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
jj squash --from <revset> --into <dest>  # Squash all commits in revset into <dest>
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
jj diffedit -r <rev>              # Edit contents of a commit without checking it out
jj split                           # Split a commit into multiple commits interactively
jj abandon <rev>                   # Hide commit and rebase descendants
jj duplicate <rev>                 # Create a new commit with same content (new change ID)
jj restore --from <rev> <path>    # Restore specific paths from another revision
jj restore --from <rev>           # Restore all files from another revision
jj revert -r <rev>                # Apply the reverse of a revision (like git revert)
jj absorb                          # Move working copy changes into appropriate ancestor commits
jj fix                             # Update files with formatting fixes (runs configured fixers)
jj metaedit                        # Edit metadata (author, committer, etc.) without changing content
jj simplify-parents                # Remove redundant parent edges from commits
jj parallelize <rev1> <rev2>      # Make commits siblings instead of parent-child
jj interdiff -from <rev1> -to <rev2>  # Show diff between the diffs of two revisions
jj show <rev>                      # Show commit description and full diff
jj evolog -r <rev>                 # Show how a change evolved (all versions of a change ID)
```

### Navigation

```bash
jj next                  # Move working copy to child commit
jj next --edit           # Move working copy to child commit and edit it
jj prev                  # Move working copy to parent commit
jj prev --edit           # Move working copy to parent commit and edit it
jj arrange               # Interactively rearrange the commit graph
jj bisect                # Find a bad revision by bisection (like git bisect)
```

### Bookmarks and Tracking

```bash
jj bookmark list                           # List local bookmarks
jj bookmark list --all                     # Show local and remote bookmarks
jj bookmark create <name> -r @            # Create bookmark at working copy
jj bookmark set <name> -r <rev>           # Create or update bookmark by name
jj bookmark move <name> -r <rev>          # Move existing bookmark to revision
jj bookmark move --from <rev> --to <rev>  # Move bookmarks matching a revset
jj bookmark advance <name>                # Advance bookmark to closest descendant
jj bookmark rename <old> <new>            # Rename a bookmark
jj bookmark delete <name>                 # Delete bookmark (propagates deletion on push)
jj bookmark forget <name>                 # Forget bookmark without marking as deleted
jj bookmark track <name>                   # Track a newly created local bookmark (no @origin suffix)
jj bookmark track <name> --remote=origin  # Start tracking an existing remote bookmark
jj bookmark untrack <name> --remote=origin # Stop tracking a remote bookmark

# Shorthand aliases (jj b):
jj b c <name> -r @     # bookmark create
jj b s <name> -r <rev> # bookmark set
jj b m <name> -r <rev> # bookmark move
jj b d <name>          # bookmark delete
jj b t <name>                  # bookmark track (new local bookmark)
jj b t <name> --remote=origin  # bookmark track (existing remote bookmark)
```

### Rebasing and Conflicts

```bash
# Specifying WHAT to rebase (pick one):
jj rebase -o <dest>            # Rebase working copy branch onto <dest> (default: -b @)
jj rebase -b <rev> -o <dest>  # Rebase entire branch containing <rev> onto <dest>
jj rebase -s <src> -o <dest>  # Rebase <src> and all descendants onto <dest>
jj rebase -r <rev> -o <dest>  # Rebase only <rev> (fill hole by rebasing its descendants onto its parents)

# Specifying WHERE to rebase (pick one):
# -o / --onto (alias: -d)      Rebase onto target; existing descendants of target unaffected
# -A / --insert-after          Insert after target; target's descendants rebase onto the result
# -B / --insert-before         Insert before target; target and descendants rebase onto the result

# Examples:
jj rebase -s <src> -o <dest>  # Move <src> chain onto <dest>
jj rebase -r <rev> -A <after> # Insert <rev> after <after>, descendants follow
jj rebase -r <rev> -B <before># Insert <rev> before <before>

jj resolve                     # Use external merge tool to resolve conflicts
jj workspace update-stale      # Update working copy if it becomes stale
```

### Git Integration

```bash
jj git clone <url>             # Clone a Git repo (colocated by default)
jj git clone --no-colocate <url>  # Clone without colocation (hides .git inside .jj)
jj git init                  # Create a new Git-backed repo (colocated by default)
jj git init --no-colocate    # Create without colocation
jj git fetch                 # Fetch from default remote
jj git fetch --remote origin # Fetch from specific remote
jj git push                  # Push tracked bookmarks to remote (not "jj push")
jj git push --bookmark main  # Push specific bookmark
jj git export                # Update underlying Git repo with jj changes
jj git import                # Update jj repo with changes made in underlying Git repo
jj git remote add <name> <url>    # Add a Git remote
jj git remote remove <name>       # Remove a Git remote
jj git remote rename <old> <new>  # Rename a Git remote
jj git remote list                # List Git remotes
jj git root                            # Show the underlying Git directory
jj git colocation status               # Show current colocation status
jj git colocation enable               # Convert to colocated repo (jj + git in same dir)
jj git colocation disable              # Convert to non-colocated repo (.git hidden in .jj)

# Move bookmark along with working copy (before pushing)
jj bookmark move --from "heads(::@- & bookmarks())" --to "@-"
# Or use the alias: jj tug
```

### Operation Log (Undo/Redo)

```bash
jj op log                        # Show history of all operations
jj op show <op-hash>             # Show changes made by a specific operation
jj op diff <op1> <op2>           # Compare repo state between two operations
jj op restore <op-hash>          # Restore repo to state after given operation
jj op revert <op-hash>           # Create a new operation that reverts an earlier one
jj op abandon <op-hash>          # Abandon operation history (garbage collection)
jj undo                          # Undo the last operation
jj redo                          # Redo the most recently undone operation
jj log --at-op=<op-hash>         # View repo state at a specific operation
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
jj rebase -o main              # Move working copy branch onto main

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

### File Operations

```bash
jj file list [<path>]             # List files in working copy (or a revision)
jj file list -r <rev> [<path>]    # List files at a specific revision
jj file show <path>               # Print file contents in working copy
jj file show -r <rev> <path>      # Print file contents at a specific revision
jj file search <pattern>          # Search for content in files
jj file search -r <rev> <pattern> # Search in a specific revision
jj file chmod x <path>            # Set executable bit on a file
jj file chmod n <path>            # Remove executable bit from a file
jj file track <path>              # Start tracking an untracked file
jj file untrack <path>            # Stop tracking a file (after gitignoring it)
jj file annotate <path>           # Show which change introduced each line (like git blame)
jj file annotate -r <rev> <path>  # Annotate at a specific revision
```

## Workspaces

Workspaces allow multiple working copies of the same repo (like `git worktree`):

```bash
jj workspace list                  # List all workspaces
jj workspace root                  # Show root of current workspace
jj workspace add <path>            # Add a new workspace at <path>
jj workspace rename <new-name>     # Rename the current workspace
jj workspace forget <name>         # Stop tracking a workspace's working-copy commit
jj workspace update-stale          # Update working copy if it becomes stale
```

A working copy becomes stale when:
- Another workspace modified your working-copy commit
- An operation failed midway
- Storage backend lost operation history

## Tags

```bash
jj tag list                        # List all tags
jj tag set <name> -r <rev>         # Create or update a tag
jj tag delete <name>               # Delete a tag
```

## Configuration

```bash
jj config list                             # List all config variables and values
jj config list --user                      # List user-level config
jj config get <key>                        # Get a specific config value
jj config set --user <key> <value>         # Set a user-level config value
jj config unset --user <key>               # Unset a user-level config value
jj config path --user                      # Print path to user config file
jj config edit --user                      # Open user config file in $EDITOR
```

### Common Config Examples

```bash
jj config set --user ui.editor "vim"
jj config set --user ui.diff-editor "meld"
jj config set --user user.name "Your Name"
jj config set --user user.email "you@example.com"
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
