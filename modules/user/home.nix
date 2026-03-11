{
  config,
  pkgs,
  inputs,
  lib,
  isLinux ? false,
  isDarwin ? false,
  ...
}:

let

  commonPackages = with pkgs; [
    # CLI tools
    sops
    unstable.gemini-cli
    glow
    zotero
    devenv
    nixfmt-rfc-style
    cmake
    mosh
    vscode
    just
    dust
    sox
    unstable.typst
    watchexec
    dysk
    dua
    fd
    ouch
    nextcloud-client
    devenv
    poppler-utils
    ripgrep
    sd
    # GUI apps (cross-platform)
    adwaita-icon-theme
    anki-bin
    qalculate-gtk
    unstable.spotify
    unstable.keymapp
    obsidian
  ];

  linuxPackages = with pkgs; [
    appimage-run
    ffmpeg
    gparted
    loupe
    playerctl
    vlc
    google-chrome
    webtorrent_desktop
    snapshot
  ];

  darwinPackages = with pkgs; [
    raycast
    alt-tab-macos
    betterdisplay
  ];
in
{
  home-manager.users.cabero = {
    services.syncthing = {
      enable = true;
      package = pkgs.unstable.syncthing;
      overrideDevices = false;
      overrideFolders = false;
      guiAddress = "0.0.0.0:8384";
      settings = {
      };
    };
    gtk = lib.mkIf isLinux {
      enable = true;
      iconTheme = {
        package = pkgs.adwaita-icon-theme;
        name = "Adwaita";
      };
    };
    home = {
      username = "cabero";
      packages =
        commonPackages ++ lib.optionals isLinux linuxPackages ++ lib.optionals isDarwin darwinPackages;
    };
    programs.home-manager.enable = true;
  };
}
