{
  config,
  lib,
  ...
}:
{
  my.profiles.work.enable = true;

  sops = {
    defaultSopsFile = ../../secrets/work.yaml;
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
    # Without systemd there is no $XDG_RUNTIME_DIR, so decrypt into the home directory.
    defaultSecretsMountPoint = "${config.home.homeDirectory}/.local/state/sops/secrets.d";
  };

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
    ../../modules/work/privacy-proxy.nix
  ];

  home = {
    username = config.my.user.name;
    homeDirectory = "/home/${config.my.user.name}";
    stateVersion = "26.05";
  };

  programs.home-manager.enable = true;
}
