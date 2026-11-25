{
  config,
  lib,
  pkgs,
  flakePath,
  ...
}:
let
  flake = "(builtins.getFlake \"${flakePath}\")";
in
{
  sops = {
    defaultSopsFile = ../../secrets/work.yaml;
    age.keyFile = "/home/cabero/.config/sops/age/keys.txt";
    # Without systemd there is no $XDG_RUNTIME_DIR, so decrypt into the home directory.
    defaultSecretsMountPoint = "/home/cabero/.local/state/sops/secrets.d";

    # modules/work/hm.nix reads this; on macOS it is declared in desktop.nix.
    secrets."work/grafana-service-account-token" = { };
    secrets."work/gitlab-api-token" = { };
  };

  home.sessionVariablesExtra = ''
    export GITLAB_TOKEN="$(cat ${config.sops.secrets."work/gitlab-api-token".path})"
  '';

  programs.nushell.extraEnv = ''
    $env.GITLAB_TOKEN = (open ${config.sops.secrets."work/gitlab-api-token".path} | str trim)
  '';

  # kamino runs Linux without systemd, so sops-nix's default activation
  # (which delegates to systemctl) silently skips secret decryption. Override
  # it to run sops-install-secrets directly on every home-manager activation.
  home.activation.sops-nix = lib.mkForce (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      # sops-install-secrets requires XDG_RUNTIME_DIR to be set, even though no systemd creates it.
      export XDG_RUNTIME_DIR="${config.home.homeDirectory}/.local/state/sops"
      ${builtins.head config.systemd.user.services.sops-nix.Service.ExecStart}
    ''
  );

  imports = [
    ../../modules/work/fish.nix
    ../../modules/work/hm.nix
    ../../modules/work/mcp.nix
    ../../modules/opencode/server.nix
  ];

  openchamber.server.enable = true;

  home = {
    username = "cabero";
    homeDirectory = "/home/cabero";
    stateVersion = "26.05";

    packages = [ pkgs.uv ];
  };

  programs = {
    home-manager.enable = true;

    # Override helix nixd config for this host
    helix.languages.language-server.nixd = {
      command = "nixd";
      args = [ ];
      config.nixd = {
        nixpkgs.expr = "import ${flake}.inputs.nixpkgs { }";
        formatting.command = [ "nixfmt" ];
        options = {
          home-manager.expr = lib.mkForce "${flake}.homeConfigurations.kamino.options";
        };
      };
    };
  };
}
