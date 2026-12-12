{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    inputs.nixos-hardware.nixosModules.raspberry-pi-4
    ./fan-control
  ];

  services.fan-control.enable = true;

  # The Pi profile defaults to an uncached downstream kernel. The stock ARM64
  # kernel supports Pi 4 and is available from the nixpkgs binary cache.
  boot.kernelPackages = pkgs.linuxPackages;

  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "ext4";
  };

  swapDevices = [ ];
  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
