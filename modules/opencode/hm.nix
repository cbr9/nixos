{
  pkgs,
  config,
  ...
}:
{
  programs.mcp = {
    enable = true;
    servers = {
      nixos = {
        command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
      };
      context7 = {
        url = "https://mcp.context7.com/mcp";
        headers = {
          CONTEXT7_API_KEY = "{env:CONTEXT7_API_KEY}";
        };
      };
      gh_grep = {
        url = "https://mcp.grep.app";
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

  programs.opencode = {
    enable = true;
    package = pkgs.master.opencode;
    enableMcpIntegration = true;
    context = ''
      # Version Control

      This system uses **Jujutsu (jj)** for version control, not git directly.

      - ALWAYS use `jj` commands instead of `git` commands
      - Never run `git commit`, `git add`, `git push`, `git status`, or any other `git` subcommand
      - Use `jj git push` when pushing to remotes
      - Use `jj git fetch` when fetching from remotes
      - Use `jj status` / `jj diff` / `jj log` to inspect state
      - Use `jj describe -m "..."` to set commit messages
      - Use `jj new` to create a new empty commit
      - Use `jj commit -m "..."` to describe and advance in one step
      - Refer to the jj-vcs skill for the full command reference

      # Nix Work

      When working on anything Nix-related (packages, modules, options, NixOS configuration):

      - ALWAYS use the `nixos` MCP server to look up options, packages, and module documentation before guessing
      - When you need to inspect a package definition, module, or option source, fetch the relevant file directly from GitHub:
        - NixOS/nixpkgs: `https://raw.githubusercontent.com/NixOS/nixpkgs/master/<path>`
        - nix-community/home-manager: `https://raw.githubusercontent.com/nix-community/home-manager/master/<path>`
        - nix-darwin/nix-darwin: `https://raw.githubusercontent.com/nix-darwin/nix-darwin/master/<path>`
        - Use the MCP first to find the correct file path, then fetch the raw file for the full implementation
      - Do not guess package attribute names, option types, or module structure — look them up via the MCP or source
      - When adding a new package or option, verify it exists and check its current signature before writing Nix code
    '';

    settings = {
      permission = {
        external_directory = {
          "~/Code/nixos/**" = "allow";
        };
        edit = "ask";
        bash = {
          "*" = "ask";
          "grep *" = "allow";
          "rg *" = "allow";
          "fd *" = "allow";
          "find *" = "allow";
          "ls *" = "allow";
          "ls" = "allow";
          "head *" = "allow";
          "tail *" = "allow";
          "cat *" = "allow";
          "wc *" = "allow";
          "echo *" = "allow";
          "which *" = "allow";
          "type *" = "allow";
          "file *" = "allow";
          "stat *" = "allow";
          "du *" = "allow";
          "df *" = "allow";
          "pwd" = "allow";
          "date *" = "allow";
          "date" = "allow";
          "env" = "allow";
          "env *" = "allow";
          "printenv *" = "allow";
          "printenv" = "allow";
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
          "less *" = "allow";
          "man *" = "allow";
          "nix *" = "allow";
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
          # jj mutating ops (require ask)
          "jj *" = "ask";
        };
      };
      plugin = [
        "@tarquinen/opencode-dcp@3.1.12"
        "@mohak34/opencode-notifier@0.2.5"
        "opencode-pty"
        "opencode-websearch-cited@1.2.0"
      ];
    };
    web = {
      enable = true;
      extraArgs = [
        "--hostname"
        "0.0.0.0"
        "--port"
        "28451"
      ];
    };
    skills = {
      jj-vcs = ./skills/jj-vcs;
    };
  };
}
