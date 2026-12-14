{ config, ... }:
{
  imports = [
    ./cpu.nix
    ./gpu.nix
    ./audio.nix
    ./disk.nix
    ./bluetooth.nix
  ];

  users.groups.plugdev = { };
  users.users.${config.my.user.name}.extraGroups = [ "plugdev" ];

  hardware = {
    i2c.enable = true;
  };
}
