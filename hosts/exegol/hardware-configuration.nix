# TODO: Add actual hardware config for exegol
{ ... }:
{
  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXROOT";
    fsType = "ext4";
  };

  boot.loader.grub = {
    enable = true;
    devices = [ "/dev/sda" ];
  };

  swapDevices = [ ];
}