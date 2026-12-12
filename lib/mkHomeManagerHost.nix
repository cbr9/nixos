{ inputs, lib }:
{
  system,
  hostname,
  extraModules ? [ ],
  extraSpecialArgs ? { },
}:
inputs.home-manager.lib.homeManagerConfiguration {
  inherit lib;
  pkgs = import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
    overlays = import ../nix/overlays.nix { inherit inputs system; };
  };
  extraSpecialArgs = {
    inherit inputs;
  }
  // extraSpecialArgs;
  modules = [
    inputs.nix-index-database.homeModules.nix-index
    inputs.sops-nix.homeManagerModules.sops
    ../modules/options/common.nix
    {
      my.host = {
        name = hostname;
        configType = "homeConfigurations";
        flakePath = lib.mkDefault "/home/cabero/Code/nixos";
      };
    }
    ../hosts/${hostname}
  ]
  ++ import ../modules/home-manager/common-hm-modules.nix
  ++ extraModules;
}
