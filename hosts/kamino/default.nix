{
  config,
  lib,
  pkgs,
  inputs,
  flakePath,
  ...
}:
let
  flake = "(builtins.getFlake \"${flakePath}\")";
  pinnedPkgs = import inputs.nixpkgs-pinned { system = pkgs.stdenv.hostPlatform.system; };
in
{
  sops = {
    defaultSopsFile = ../../secrets/work.yaml;
    age.keyFile = "/home/cabero/.config/sops/age/keys.txt";
  };

  imports = [
    ../../modules/user/home-dev.nix
    ../../modules/awscli/hm.nix
    ../../modules/bat/hm.nix
    ../../modules/fish/hm.nix
    ../../modules/work/fish.nix
    ../../modules/work/hm.nix
    ../../modules/gh/hm.nix
    ../../modules/git/hm.nix
    ../../modules/nushell/hm.nix
    ../../modules/zellij/hm.nix
  ];

  home = {
    username = "cabero";
    homeDirectory = "/home/cabero";
    stateVersion = "26.05";

    packages = [ pinnedPkgs.uv ];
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
