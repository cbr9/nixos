{ ... }:
{
  imports = [
    ./cpu.nix
    ./gpu.nix
    ./audio.nix
    ./disk.nix
    ./bluetooth.nix
    ./openrgb.nix
  ];
  hardware = {
    i2c.enable = true;
    sane.enable = true;
  };
}
