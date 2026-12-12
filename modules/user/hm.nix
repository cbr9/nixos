{
  pkgs,
  lib,
  config,
  ...
}:
let
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  user = config.my.user.name;
in
{
  home.username = lib.mkDefault user;
  home.homeDirectory = lib.mkDefault (if isDarwin then "/Users/${user}" else "/home/${user}");
  home.stateVersion = lib.mkDefault "26.05";
  home.pointerCursor = lib.mkIf (isLinux && config.my.profiles.desktop.enable) {
    enable = true;
    package = pkgs.adwaita-icon-theme;
    name = config.my.theme.cursor.name;
    gtk.enable = true;
    x11.enable = true;
    size = config.my.theme.cursor.size;
  };
  programs.home-manager.enable = true;
}
