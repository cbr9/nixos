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

  # Headless appliance: prevent vc4_hdmi's -EPROBE_DEFER (-517) loop on the
  # stock ARM64 kernel from thrashing udev, logind, and journald.
  boot.blacklistedKernelModules = [ "vc4" ];

  # Use DE regulatory domain for proper 5 GHz channel handling and disable
  # Broadcom firmware roaming (known to wedge brcmfmac on Pi 4).
  boot.extraModprobeConfig = ''
    options cfg80211 ieee80211_regdom=DE
    options brcmfmac roamoff=1
  '';

  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXOS_SD";
    fsType = "ext4";
  };

  swapDevices = [ ];
  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
