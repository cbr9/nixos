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
  oldUv =
    (import (builtins.fetchTarball {
      url = "https://github.com/NixOS/nixpkgs/archive/01b6809f7f9d1183a2b3e081f0a1e6f8f415cb09.tar.gz";
      sha256 = "sha256:00z9fndpvv993bkzkn3hnmkhxqigb5n2g0l83r5l1i2i8n6d6d0d";
    }) { system = pkgs.stdenv.hostPlatform.system; }).uv;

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

  darwinPackages =
    with pkgs;
    [
      raycast
      slack
      android-tools
      jetbrains-toolbox
      ruby_3_4
      cocoapods
      unstable.claude-code
      alt-tab-macos
      betterdisplay
      watchman
      kubectl
    ]
    ++ [ oldUv ];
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
