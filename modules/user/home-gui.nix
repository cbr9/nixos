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
    qalculate-gtk
    unstable.claude-code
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
    jellyfin-desktop
    adwaita-icon-theme
    google-chrome
    firefox
    anki-bin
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
