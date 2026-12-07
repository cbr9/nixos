{ pkgs, ... }:
{
  imports = [
    ./niri
    ./media-inhibit
    ./noctalia
    ./spotifyd
  ];

  programs.xwayland.enable = true;
  services.flatpak.enable = true;
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  environment.systemPackages = with pkgs; [
    wl-clipboard
    papers
    apple-cursor
    xwayland-satellite
  ];

  home-manager.users.cabero = {
    dconf.settings = {
      "org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
      };
    };
  };
}
