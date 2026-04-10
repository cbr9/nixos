{
  lib,
  inputs,
  config,
  isLinux ? false,
  isNixos ? false,
  isDarwin ? false,
  ...
}:
{
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";
  home-manager.extraSpecialArgs = {
    flakePath = config.flakePath;
    inherit
      inputs
      isLinux
      isNixos
      isDarwin
      ;
  };

  home-manager.sharedModules = [
    inputs.nix-index-database.homeModules.nix-index
    inputs.sops-nix.homeManagerModules.sops
  ]
  ++ import ./common-hm-modules.nix;
}
