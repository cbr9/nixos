{ config, inputs, ... }:
{
  nixpkgs.overlays = [
    inputs.niri.overlays.default
  ];

  programs.niri = {
    enable = true;
  };
  services.displayManager.defaultSession = "niri";

  home-manager.users.${config.my.user.name} = {
    home.file.".config/niri/config.kdl".source = ./config.kdl;
    wayland.systemd.target = "niri.service";
  };
}
