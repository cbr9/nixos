{ config, pkgs, ... }:
{
  imports = [
    ./niri
    ./media-inhibit
    ./noctalia
    ./packet
    ./localsend
  ];

  users.users.${config.my.user.name}.extraGroups = [ "seat" ];

  programs.xwayland.enable = true;
  services.flatpak.enable = true;
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  environment.systemPackages = with pkgs; [
    wl-clipboard
    papers
    xwayland-satellite
  ];

  home-manager.users.${config.my.user.name} = {
    dconf.settings = {
      "org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
      };
    };
  };
}
