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
    ../modules/options.nix
    ../modules/home-manager
    (
      { modulesPath, ... }:
      {
        networking.hostName = hostname;
        imports = [
          (modulesPath + "/installer/scan/not-detected.nix")
          (modulesPath + "/profiles/qemu-guest.nix")
          ../hosts/${hostname}
        ];
      }
    )
  ]
  ++ extraModules;
}
