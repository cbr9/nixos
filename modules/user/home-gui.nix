{
  pkgs,
  lib,
  ...
}:
let
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  # GUI apps that produce .app bundles — excluded on Darwin (managed via Homebrew casks instead)
  guiPackages =
    with pkgs;
    lib.optionals (!isDarwin) [
      vscode
      # zotero
      spotify
      keymapp
      obsidian
    ];

  linuxPackages = with pkgs; [
    appimage-run
    gparted
    loupe
    playerctl
    vlc
    adwaita-icon-theme
    google-chrome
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
