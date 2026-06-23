{
  pkgs,
  lib,
  isLinux ? false,
  isDarwin ? false,
  ...
}:
let
  # GUI apps that produce .app bundles — excluded on Darwin (managed via Homebrew casks instead)
  guiPackages = with pkgs; lib.optionals (!isDarwin) [
    vscode
    # zotero
    spotify
    keymapp
    obsidian
  ];

  linuxPackages = with pkgs; [
    appimage-run
    qalculate-gtk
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
    pixi # CLI tool — no .app bundle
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
