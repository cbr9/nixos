{ inputs, lib }:
{
  system,
  hostname,
  extraModules ? [ ],
  extraSpecialArgs ? { },
}:
inputs.home-manager.lib.homeManagerConfiguration {
  inherit lib;
  pkgs = import ../modules/nix/mkPkgs.nix {
    inherit inputs system;
  };
  extraSpecialArgs = {
    inherit inputs system;
    isLinux = lib.isLinux system;
    isNixos = false;
    isDarwin = lib.isDarwin system;
    flakePath = "/home/cabero/Code/nixos";
  }
  // extraSpecialArgs;
  modules = [
    inputs.nix-index-database.homeModules.nix-index
    inputs.sops-nix.homeManagerModules.sops
    ../hosts/${hostname}
  ]
  ++ import ../modules/home-manager/common-hm-modules.nix
  ++ extraModules;
}
