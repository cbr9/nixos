{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.microcode-amd
  ];

  virtualisation.libvirtd.enable = true;
}
