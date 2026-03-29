{
  pkgs,
  lib,
  isLinux ? false,
  isDarwin ? false,
  ...
}:
let
  guiPackages = with pkgs; [
    vscode
    zotero
    jellyfin-desktop
    adwaita-icon-theme
    anki-bin
    qalculate-gtk
    unstable.spotify
    unstable.keymapp
    obsidian
  ];

  linuxPackages = with pkgs; [
    appimage-run
    gparted
    loupe
    playerctl
    vlc
    google-chrome
    firefox
    webtorrent_desktop
    snapshot
  ];

  darwinPackages = with pkgs; [
    raycast
    pixi
    alt-tab-macos
    betterdisplay
  ];
in
{
  gtk = lib.mkIf isLinux {
    enable = true;
    iconTheme = {
      package = pkgs.adwaita-icon-theme;
      name = "Adwaita";
    };
  };
  home.packages =
    guiPackages ++ lib.optionals isLinux linuxPackages ++ lib.optionals isDarwin darwinPackages;
}
