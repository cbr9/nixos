{ inputs, lib }:
{
  system,
  hostname,
  extraModules ? [ ],
}:
inputs.nix-darwin.lib.darwinSystem {
  inherit system;
  specialArgs = {
    inherit inputs system lib;
    isLinux = false;
    isNixos = false;
    isDarwin = true;
  };
  modules = [
    inputs.home-manager.darwinModules.home-manager
    inputs.sops-nix.darwinModules.sops
    inputs.nix-index-database.darwinModules.nix-index
    inputs.nix-homebrew.darwinModules.nix-homebrew
    ../modules/options.nix
    ../modules/home-manager
    ../hosts/${hostname}
  ]
  ++ extraModules;
}
