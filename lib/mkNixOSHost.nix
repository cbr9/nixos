{ inputs, lib }:
{
  system,
  hostname,
  extraModules ? [ ],
}:
lib.nixosSystem {
  inherit system;
  specialArgs = {
    inherit inputs system lib;
    isLinux = true;
    isNixos = true;
    isDarwin = false;
  };
  modules = [
    inputs.home-manager.nixosModules.home-manager
    inputs.nix-index-database.nixosModules.nix-index
    inputs.sops-nix.nixosModules.sops
    ../modules/options/common.nix
    ../modules/options/nixos.nix
    ../modules/home-manager
    (
      { ... }:
      {
        networking.hostName = hostname;
        my.host = {
          name = hostname;
          configType = "nixosConfigurations";
        };
        imports = [
          ../hosts/${hostname}
        ];
      }
    )
  ]
  ++ extraModules;
}
