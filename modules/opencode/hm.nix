{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  # Files that hold credentials, as path fragments. Reading them is denied
  # through the read tool and through the shell commands that print files.
  credentialPaths = [
    "sops-nix/"
    "sops/"
    "opencode/auth.json"
    "glab-cli/"
    "gh/hosts.yml"
    ".aws/credentials"
    ".aws/sso/cache/"
    ".aws/cli/cache/"
    ".docker/config.json"
    ".kube/config"
    ".netrc"
    ".pgpass"
    ".git-credentials"
    ".ssh/id_"
  ];
  fileReaders = [
    "cat"
    "head"
    "tail"
    "bat"
    "grep"
    "rg"
    "jq"
    "yq"
    "sort"
    "uniq"
    "cut"
    "diff"
  ];
  denyCredentialReads = lib.listToAttrs (
    map (path: lib.nameValuePair "*/${path}*" "deny") credentialPaths
  );
  denyCredentialShellReads = lib.listToAttrs (
    lib.concatMap (
      cmd: map (path: lib.nameValuePair "${cmd} *${path}*" "deny") credentialPaths
    ) fileReaders
  );
  workSpeechMcp = {
    port = 8765;
    project = "${config.home.homeDirectory}/Code/work/machine-learning/example-repo/.ws/eval-api-api/projects/work_speech";
    log = "${config.home.homeDirectory}/Library/Logs/work-speech-mcp.log";
    # The server reads the Postgres reference and the like from the session
    # variables, and runs `op` and `uv` from the profile.
    script = pkgs.writeShellScript "work-speech-mcp" ''
      . ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh
      export PATH="${config.home.profileDirectory}/bin:/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
      exec ${pkgs.uv}/bin/uv run \
        --project "${workSpeechMcp.project}" \
        --extra api \
        eval-tool api mcp \
        --transport streamable-http \
        --host 127.0.0.1 \
        --port ${toString workSpeechMcp.port} \
        --cache-mb 256
    '';
  };
in
{
  # Served once and kept running, so a reload of opencode only reconnects, and
  # the result cache survives it. Bound to localhost: the tools can start
  # evaluations and the server has no login.
  launchd.agents.work-speech-mcp = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [ "${workSpeechMcp.script}" ];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Background";
      StandardOutPath = workSpeechMcp.log;
      StandardErrorPath = workSpeechMcp.log;
    };
  };

  systemd.user.services.work-speech-mcp = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.Description = "work speech evaluation MCP server";
    Service = {
      ExecStart = "${workSpeechMcp.script}";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "default.target" ];
  };

  programs.mcp = {
    enable = true;
    servers = {
      context7 = {
        url = "https://mcp.context7.com/mcp";
        headers = {
          CONTEXT7_API_KEY = "{env:CONTEXT7_API_KEY}";
        };
      };
      gh_grep = {
        url = "https://mcp.grep.app";
      };
      weave = {
        command = "weave-mcp";
      };
      arxiv = {
        type = "stdio";
        command = "${pkgs.uv}/bin/uvx";
        args = [
          "--from"
          "arxiv-mcp-server[pdf,pro]==0.8.2"
          "arxiv-mcp-server"
        ];
      };
      playwright = {
        command = "${pkgs.playwright-test}/bin/playwright";
        args = [
          "mcp"
          "--headless"
          "--isolated"
        ];
      };
    };
  };

  sops.secrets."context7/api-key" = {
    sopsFile = ../../secrets/personal.yaml;
  };

  home.sessionVariablesExtra = ''
    export CONTEXT7_API_KEY="$(cat ${config.sops.secrets."context7/api-key".path})"
  '';

  programs.nushell.extraEnv = ''
    $env.CONTEXT7_API_KEY = (open ${config.sops.secrets."context7/api-key".path} | str trim)
  '';

  home.packages = [
    (pkgs.writeShellApplication {
      name = "jj-ws-add";
      runtimeInputs = [ config.programs.jujutsu.package ];
      text = builtins.readFile ./scripts/jj-ws-add.sh;
    })
    (pkgs.writeShellApplication {
      name = "jj-ws-gc";
      runtimeInputs = [ config.programs.jujutsu.package ];
      text = builtins.readFile ./scripts/jj-ws-gc.sh;
    })
    pkgs.playwright-test
    pkgs.claude-code
  ];

  programs.opencode = {
    enable = true;
    enableMcpIntegration = true;
    context = ''
      # File Editing

      - ALWAYS use the `edit` tool to modify existing files, and the `write` tool to create new files or fully replace their content
      - NEVER use Python (`python`, `python3`, `python -c`, heredocs piped into python, etc.) to edit, patch, or rewrite files
      - Likewise, never use `sed -i`, `perl -i`, `awk`, `tee`, `cat <<EOF >`, or shell redirection to modify files
      - If an edit is large or repetitive, make multiple `edit` calls (or use `replaceAll`) instead of scripting it

      # Searching

      - Prefer the built-in `grep` and `glob` tools for searching file contents and paths
      - In the shell, use `rg` instead of `grep` and `fd` instead of `find`. They are faster, respect `.gitignore`, and skip hidden and ignored files by default (`rg --hidden --no-ignore` / `fd -HI` to include them)

      # Background Commands

      When a command runs in the background, whether you started it with `background: true` or the user sent it to the background while it was running, you get a notification when it finishes.
      - Never run `sleep`, `wait`, or a polling loop to wait for it, and do not repeatedly check its output or status
      - Continue with other work that does not depend on it, or end your turn if there is none; pick up from the notification

      # Scratch Files

      Several agents run at the same time and share the temporary directory, so generic names like `mr_desc.md`, `d1238.json` or `q.sql` get overwritten by other agents.
      - Keep every scratch file (MR descriptions, API responses, queries, patches, logs) in your own directory: `$TMPDIR/opencode/<workspace-name>/`, or `$TMPDIR/opencode/$OPENCODE_SESSION_ID/` when you work without a workspace. Create it with `mkdir -p` before the first use
      - Never write scratch files directly into `$TMPDIR/opencode/` or into another agent's directory
      - Delete your scratch directory when you clean up the workspace

      # Subagents

      Use subagents whenever it is appropriate for the task:
      - Use the `explore` subagent for broad codebase searches or open-ended questions about how something works, instead of running many searches yourself
      - Use the `general` subagent to run independent units of work in parallel (e.g. researching several questions, or investigating separate parts of a codebase at once)
      - ALWAYS start subagents in the background (`background: true`). You get a notification when each one finishes; do not sleep, poll, or check on them in the meantime (see Background Commands). Keep working on what does not depend on their results, or end your turn
      - Give each subagent complete context and a clear, self-contained task, since it starts without your conversation history
      - Do NOT use subagents for small tasks you can finish in about ten direct tool calls or fewer (e.g. reading a known file, a single grep, a change in one or two files). Every subagent starts cold: it pays for the full system prompt and re-reads files you already know, and you pay again to write its prompt and review its result

      ## Breaking up tasks

      Before starting a non-trivial task, break it up into atomic parts: each part is one logical change or question with a clear, verifiable outcome, matching one commit. Keep the commits atomic even when you do the work yourself.
      - Delegate a part to its own `general` subagent only when it is sizable (roughly more than ten tool calls, or lots of noisy reading) or when parts are independent and worth running in parallel. Do small parts yourself
      - Run parts that are independent in parallel; run dependent parts one after another, once the part they depend on is finished
      - Parallel subagents must touch disjoint files. Tell each subagent which files it owns and that it must not create commits, move bookmarks or push
      - Subagents work in your workspace: do not tell them to create their own workspace or move their session. A move invalidates the subagent's prompt cache and stops it sharing cached prompt prefixes with its siblings. Give a subagent its own workspace only when it needs real isolation, such as overlapping files or its own commit stack
      - You coordinate: plan the parts, start the subagents, review their results, create the commits (one per part, see Version Control) and verify the combined result

      # Monitoring MRs

      When the user asks you to monitor, watch, babysit or follow up on one or more MRs (review comments, work-bot comments, CI failures), load the `mr-watch` skill and follow it, even if the request spells out its own steps. Use the user's instructions to fill in or override the skill's details.
      - Start a `wait.start` (OpenChamber tool, called through `execute`) instead of a scheduled task or a polling loop. A session can watch several MRs at once, one watch per MR; a wake ends only the watch of the MR it names, so call `wait.start` again for that MR after every wake, and for every open MR of a stack. It only reports changes from the moment it starts, so also do one manual check of the current CI status and unresolved comments of every MR right after starting it

      # Secrets

      Never read a secret into your output. Secrets live in 1Password, and you pass them to commands with `op run`:
      - `op run -- <command>` replaces every environment variable that holds a secret reference (`op://<vault>/<item>/<field>`) with the secret, only for that command, and masks the secret in its output
      - Some variables already hold references, e.g. `PGPASSWORD` for the shared ephemeral Postgres user, so `op run -- <command>` passes them on without you seeing them
      - For any other secret, write only the references (never the values) into an env file in your scratch directory and run `op run --env-file "$TMPDIR/opencode/<workspace-name>/secrets.env" -- <command>`. Find references with `op item list`
      - `op read`, `op item get`, `op inject`, `op document get` and `op run --no-masking` are denied. Do not work around the masking: never print, encode, transform, or write a secret to a file, and never put one into a command line, a commit, an MR, or a message
      - `env`, `printenv` and `echo` with a `$` are denied because they can print secrets from the environment. To check whether a variable is set, use `test -n "$NAME" && echo set || echo unset`

      # Version Control

      This system uses **Jujutsu (jj)** for version control, not git directly.

      - ALWAYS use `jj` commands instead of `git` commands
      - Never run `git commit`, `git add`, `git push`, `git status`, or any other `git` subcommand
      - Use `jj git push` when pushing to remotes
      - Use `jj git push --tracked` to push all tracked branches at once
      - Use `jj git fetch` when fetching from remotes
      - Use `jj status` / `jj diff` / `jj log` to inspect state
      - Use `jj describe -m "..."` to set commit messages
      - Use `jj new` to create a new empty commit
      - Use `jj commit -m "..."` to describe and advance in one step
      - ALWAYS pass `-m`/`--message` to any command that would otherwise open an editor (e.g. `jj squash -m "..."`, `jj split -m "..."`, `jj describe -m "..."`, `jj commit -m "..."`). There is no interactive editor available, so omitting it fails with a "failed to open editor" error
      - Refer to the jj-vcs skill for the full command reference

      ## Agent Workflow

      Moving the session changes the environment and tool catalog in the prompt and invalidates the prompt cache, so avoid it when you can. If your session already runs inside a dedicated workspace for this task (`jj workspace list` shows your working directory as a non-`default` workspace, and for a ticket its name matches the ticket ID), skip step 1 and do not move the session. Mention to the user that starting the session inside the workspace directory saves the cache miss.

      When you receive a task that involves making changes, your **first action** must be:
      1. Run `jj-ws-add <workspace-name>` from the repository. It creates the workspace in `<repo>/.ws/<workspace-name>` (inside the repository's main checkout, ignored by jj), records your session ID in its `.jj/opencode-session`, and prints the path. Extra arguments go to `jj workspace add` (e.g. `-r main`). Then move your session into that directory with Code Mode: `execute` calling `tools.opencode.session_move({ directory: "<printed path>" })`. The move takes effect after the current call, so do the rest of the work in later calls. If `session_move` is unavailable, pass the printed path as `workdir` to every shell call and use absolute paths for file tools. Never create workspaces with `jj workspace add ../<name>` or anywhere else (if you're working from a Linear ticket, the name is the lowercased ticket ID only, e.g. `fix-login-timeout`, never something like "fix-login-timeout". Without a ticket, use a short descriptive name of at most 3 words)
      2. Run `jj new -m '<description>'` before touching any files

      Do NOT skip step 1. The workspace MUST be created before any commit or file edit.

      **Pre-edit verification checkpoint.** Before your FIRST file edit in any session, verify the setup is actually in place: run `jj workspace list` and `jj status` to confirm you are in a dedicated (non-`default`) workspace sitting on a fresh commit for this task. If you cannot confirm both, run the Agent Workflow (or Linear Ticket Workflow) steps NOW before editing.

      This applies even at the very start of a session and immediately after a context compression. A summarized or compressed history does NOT prove the workspace/commit setup was ever done — never assume prior setup from a summary. When in doubt, re-verify with `jj` commands.

      For each subsequent set of changes, repeat step 2 before making more edits.

      Keep commits as atomic as possible: one logical change per commit. If a task involves multiple independent changes (e.g. fix a bug AND update config), create a separate commit for each with `jj new -m '...'` between them. Do not bundle unrelated changes into a single commit.

      ## Shared History Guard

      Other agents work in other workspaces of the same repository, often on the same stack. Rewriting a commit rebases everything above it, which leaves the working copy of any workspace sitting higher in the stack stale and can put conflicts into its commits.

      Before any command that rewrites a commit other than your own `@` (`jj squash --into/--from`, `jj edit`, `jj describe -r`, `jj rebase`, `jj absorb`, `jj split -r`, `jj abandon`, `jj restore --into`, `jj diffedit -r`, ...), check which other workspaces sit on top of it:

      ```sh
      jj log -r 'descendants(<target>) & working_copies() ~ @'
      ```

      If that lists any workspace, STOP and ask the user before rewriting. Name the workspaces, when their commits last changed, and the session that owns each one (the ID in `<workspace>/.jj/opencode-session`). Also run this check for the bottom-most commit of a range before rewriting a whole stack.

      ## Workspace Cleanup

      `jj-ws-gc` lists the workspaces of the current repository with their status (`merged`, `N unmerged`, `stale`, `missing`), last change, owning session and path.
      - When your work in a workspace is done (pushed, or abandoned at the user's request), remove it from the main checkout with `jj-ws-gc --remove <workspace-name>`. It abandons the empty working-copy commit, forgets the workspace, and deletes its directory and its scratch directory. It refuses workspaces with unmerged commits or uncommitted changes; only pass `--force` when the user confirms the work is pushed or not needed
      - Never remove a workspace owned by another session without asking the user. When the user asks to tidy up, show the `jj-ws-gc` listing first, then remove what they approve (`jj-ws-gc --merged` removes every merged workspace)

      ## Branch Management

      When managing multiple branches or PRs, maintain a `----` separator commit:
      - Create an empty commit with description `----` (`jj new -m '----'`) that acts as a structural merge point
      - All active PR branches should be parents of (merge into) this commit
      - All long-term WIP branches fork off this commit
      - Keep the `----` commit empty — no source file changes, ever

      This gives you an instant conflict signal: a conflict *at* `----` means two PR branches conflict with each other (they can't be merged independently); a conflict *above* `----` means WIP branches are affected but PRs are still safely independent.

      Push all tracked branches at once with `jj git push --tracked`.

      ## Decision Making

      When facing open questions or implementation choices, ALWAYS use the `question` tool to ask the user before proceeding. Do not guess or pick a default silently. Examples of things to ask about: which file or module to edit, which approach or algorithm to use, whether to create a new module vs. extend an existing one.

      If you are ever unsure whether the workspace/commit setup has been done (for example after a context compression), STOP and verify with `jj workspace list` and `jj status` before any edit. Treat missing workspace/commit setup as a blocking condition — do not edit files until it is resolved.

      ## Linear Ticket Workflow

      Before starting work on any new task:
      1. Use the `question` tool to ask the user for a Linear ticket identifier (e.g. ABC-123).
      2. If the user says there is no ticket, create one:
         a. List the available projects with `linear_list_projects`.
         b. Use the `question` tool to ask the user which project the ticket should belong to, presenting the projects from step (a) as the options.
         c. Create the issue with `linear_save_issue`, passing a concise title describing the task and the chosen `project`, then confirm the created issue identifier with the user.
      3. Fetch the issue with `linear_get_issue` to obtain its `gitBranchName` field. The format is `<username>/<id>-<slugified-title>` (e.g. `alice/scce-42-fix-auth`); it is used as the bookmark name. The workspace name is the lowercased ticket ID only (e.g. `scce-42`), never the slug.
      4. Run `jj workspace list` and check whether a workspace already exists for that ticket (look for a workspace named after the ticket ID). If one exists, compare its `.jj/opencode-session` with `$OPENCODE_SESSION_ID`. If it is yours, or the user tells you to take it over, switch to it and run `jj new -m '<description>'` before making any changes — do NOT create a duplicate workspace. If another session owns it, ask the user whether to take it over or create a second workspace named `<ticket-id>-2`.
      5. If no workspace exists yet:
         a. Use the `question` tool to ask which branch the work should be based on (e.g. `master`, `main`, or another branch).
         b. Follow the Agent Workflow steps above to create the workspace (named after the lowercased ticket ID), then create the initial commit on top of the chosen branch with `jj new <base-branch> -m '<description>'`.
         c. Run `jj bookmark set <gitBranchName> -r @` so the branch name matches the Linear issue.
         d. Track the bookmark before pushing it: run `jj bookmark track <gitBranchName>` (no `@origin` suffix for a newly created local bookmark). After tracking, push with `jj git push --bookmark <gitBranchName>` and future pushes can use `jj git push --tracked`.
         e. Create a draft GitLab MR: run `glab mr create --draft --title '<title>' --target-branch <base> --yes` (use the Linear ticket title and the base branch chosen in step 5a).
      6. At the end of the task (after all commits and pushes), update the MR description: run `glab mr view --branch <gitBranchName>` to fetch the MR, then run `glab mr update <gitBranchName> --description '<description>'` with a summary of the work done. Note: `glab mr view` with no arguments does not work with jj because git is in detached HEAD state — always pass `--branch <gitBranchName>` explicitly.
      7. Clean up the workspace as soon as the MR is pushed and its description updated; do not wait for the user to end the session. Switch back to the main checkout and run `jj-ws-gc --remove <workspace-name>` (see Workspace Cleanup).
    '';

    settings = {
      # OpenChamber writes this folder itself. The shared `opencode serve
      # --service` it connects to cannot receive its plugin at startup.
      plugins = [
        "${config.home.homeDirectory}/.config/openchamber/plugins/openchamber"
      ];
      # Not in programs.mcp: its opencode transform drops `protocol`. The server
      # (MCP SDK 2.x) takes both handshakes; 2026-07-28 is stateless, so a
      # restart of the server needs no new session.
      mcp.work-speech = {
        type = "remote";
        url = "http://127.0.0.1:${toString workSpeechMcp.port}/mcp";
        protocol = "2026-07-28";
      };
      permission = {
        external_directory = {
          "~/Code/nixos/**" = "allow";
          "~/Code/.ws/**" = "allow";
        };
        edit = "ask";
        # Nix serializes attribute names alphabetically and the last matching
        # rule wins, so a more specific pattern must sort after the broader one
        # (e.g. "cat *.netrc*" after "cat *").
        read = {
          "*" = "allow";
          "*.env" = "ask";
          "*.env.*" = "ask";
          "*.env.example" = "allow";
        }
        // denyCredentialReads;
        bash = denyCredentialShellReads // {
          "*" = "ask";
          # Ask for approval before attempting sudo. PAM still handles elevation.
          "sudo" = "ask";
          "sudo *" = "ask";
          # rm on the home directory or / itself, with any flags. "/?" and
          # "~/?" catch the globs "/*" and "~/*" (patterns can't escape "*").
          "rm *--no-preserve-root*" = "deny";
          "rm * /" = "deny";
          "rm * / *" = "deny";
          "rm * /?" = "deny";
          "rm * ~" = "deny";
          "rm * ~ *" = "deny";
          "rm * ~/" = "deny";
          "rm * ~/?" = "deny";
          "rm * $HOME" = "deny";
          "rm * $HOME *" = "deny";
          "rm * $HOME/" = "deny";
          "rm * $HOME/?" = "deny";
          "rm * \"$HOME\"" = "deny";
          "rm * \"$HOME\"/?" = "deny";
          "grep *" = "allow";
          "rg *" = "allow";
          "fd *" = "allow";
          "find *" = "allow";
          # find can run or delete things
          "find *-delete*" = "deny";
          "find *-exec*" = "deny";
          "find *-ok*" = "deny";
          "find *-fprint*" = "deny";
          "find *-fls*" = "deny";
          "ls *" = "allow";
          "ls" = "allow";
          "head *" = "allow";
          "tail *" = "allow";
          "cat *" = "allow";
          "wc *" = "allow";
          "echo *" = "allow";
          "env" = "deny";
          "env *" = "deny";
          "printenv" = "deny";
          "printenv *" = "deny";
          "which *" = "allow";
          "type *" = "allow";
          "file *" = "allow";
          "stat *" = "allow";
          "du *" = "allow";
          "df *" = "allow";
          "pwd" = "allow";
          "date *" = "allow";
          "date" = "allow";
          "dirname *" = "allow";
          "basename *" = "allow";
          "realpath *" = "allow";
          "readlink *" = "allow";
          "sort *" = "allow";
          "uniq *" = "allow";
          "cut *" = "allow";
          "tr *" = "allow";
          "diff *" = "allow";
          "jq *" = "allow";
          "yq *" = "allow";
          "bat *" = "allow";
          # interactive pagers hang without a terminal
          "less *" = "deny";
          "man *" = "deny";
          # read-only nix; `nix run`/`nix shell` run arbitrary programs
          "nix eval *" = "allow";
          "nix build *" = "allow";
          "nix flake show *" = "allow";
          "nix flake metadata *" = "allow";
          "nix flake check *" = "allow";
          "nix search *" = "allow";
          "nix path-info *" = "allow";
          "nix why-depends *" = "allow";
          "nix log *" = "allow";
          "nix derivation show *" = "allow";
          "nix-instantiate --parse *" = "allow";
          # deny all git ops
          "git *" = "deny";
          "git" = "deny";
          # jj read-only / status ops
          "jj status" = "allow";
          "jj st" = "allow";
          "jj status *" = "allow";
          "jj st *" = "allow";
          "jj diff" = "allow";
          "jj diff *" = "allow";
          "jj log" = "allow";
          "jj log *" = "allow";
          "jj show" = "allow";
          "jj show *" = "allow";
          "jj evolog *" = "allow";
          "jj op log" = "allow";
          "jj op log *" = "allow";
          "jj op show *" = "allow";
          "jj bookmark list" = "allow";
          "jj bookmark list *" = "allow";
          "jj b list" = "allow";
          "jj b list *" = "allow";
          "jj tag list" = "allow";
          "jj workspace list" = "allow";
          "jj workspace root" = "allow";
          "jj file list" = "allow";
          "jj file list *" = "allow";
          "jj file show *" = "allow";
          "jj file search *" = "allow";
          "jj file annotate *" = "allow";
          "jj config list" = "allow";
          "jj config list *" = "allow";
          "jj config get *" = "allow";
          "jj git remote list" = "allow";
          "jj-ws-gc" = "allow";
          # 1Password: secrets only reach commands through `op run`, which
          # masks them in the output. Anything that prints a secret is denied.
          "op run *" = "allow";
          "op run *--no-masking*" = "deny";
          "op read *" = "deny";
          "op inject *" = "deny";
          "op item get *" = "deny";
          "op document get *" = "deny";
          "op item list *" = "allow";
          # jj mutating ops (require ask)
          "jj *" = "ask";
        };
      };
      formatter = {
        ruff.disabled = true;
        uv.disabled = true;
        ruff-format = {
          command = [
            "${pkgs.ruff}/bin/ruff"
            "format"
            "$FILE"
          ];
          extensions = [
            ".py"
            ".pyi"
          ];
        };
        nixfmt = {
          command = [
            "${pkgs.nixfmt}/bin/nixfmt"
            "$FILE"
          ];
          extensions = [ ".nix" ];
        };
      };
    };
    skills =
      lib.mapAttrs (name: _: "${inputs.agent-skills}/skills/${name}") (
        lib.filterAttrs (_: type: type == "directory") (builtins.readDir "${inputs.agent-skills}/skills")
      )
      // {
        jj-vcs = ./skills/jj-vcs;
        jj-consolidate-stack = ./skills/jj-consolidate-stack;
        jj-split-commit = ./skills/jj-split-commit;
        glab = ./skills/glab;
        glab-stack = ./skills/glab-stack;
        mr-watch = ./skills/mr-watch;
        multi-repo = ./skills/multi-repo;
        eval-tool = ./skills/eval-tool;
        kamino-nix-recovery = ./skills/kamino-nix-recovery;
      };
  };

  # OpenChamber writes this file too (web search choice, model state), so it
  # cannot stay a read-only store link. The real file lives in the state
  # directory. Runs after home-manager links its store copy, then replaces that
  # link with one to the state file. Each switch merges the Nix settings into
  # it, so Nix keys win and keys OpenChamber adds are kept.
  home.activation.opencodeConfigUnlink = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    link="${config.xdg.configHome}/opencode/opencode.json"
    if [ -L "$link" ] && [ "$(readlink "$link")" = "${config.xdg.stateHome}/opencode/opencode.json" ]; then
      run rm -f "$link"
    fi
  '';
  home.activation.opencodeConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    target="${config.xdg.stateHome}/opencode/opencode.json"
    rendered="${config.xdg.configFile."opencode/opencode.json".source}"
    run mkdir -p "$(dirname "$target")" "${config.xdg.configHome}/opencode"
    run ln -sfn "$target" "${config.xdg.configHome}/opencode/opencode.json"
    tmp="$(mktemp)"
    if [ -f "$target" ]; then
      merge=${pkgs.jq}/bin/jq
      if $merge -s '.[0] * .[1]' "$target" "$rendered" > "$tmp"; then
        chmod 600 "$tmp"
        run mv -f "$tmp" "$target"
      else
        warnEcho "opencode.json: merge failed, kept the existing file"
        rm -f "$tmp"
      fi
    else
      cp "$rendered" "$tmp"
      chmod 600 "$tmp"
      run mv -f "$tmp" "$target"
    fi
  '';
}
