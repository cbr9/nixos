{
  pkgs,
  lib,
  config,
  ...
}:

{
  my = {
    host.flakePath = "/Users/cabero/Code/nixos";
    profiles = {
      work.enable = true;
      desktop.enable = true;
    };
  };
  imports = import ../../modules/common-system-modules.nix ++ [
    ../../modules/1password
    ../../modules/homebrew
    ../../profiles/work/darwin.nix
  ];

  home-manager.users.cabero.imports = [
    ../../profiles/work/desktop-hm.nix
    ../../modules/user/home-gui.nix
    ../../modules/hex/hm.nix
  ];

  home-manager.users.cabero.programs.openchamber.enable = true;

  environment.systemPackages = [ pkgs.tailscale ];
  # Set your system.stateVersion - this should be specific to your darwin setup
  system.stateVersion = 4;
  system.primaryUser = "cabero";

  # Match existing Nix installation GID
  ids.gids.nixbld = 350;

  # fish shell
  programs.fish.enable = true;

  # Command Line Tools (CLT)
  # You might need to enable this if your macOS system needs them, refer to nix-darwin docs
  # programs.command-line-tools.enable = true;

  # Set the Nixpkgs channel to use
  nixpkgs.hostPlatform = "aarch64-darwin";

  # Touch ID for sudo
  security.pam.services.sudo_local.touchIdAuth = true;

  # macOS system preferences
  system.defaults = {
    dock = {
      autohide = true;
      autohide-delay = 0.0;
      mru-spaces = false; # Don't rearrange spaces based on recent use
      show-recents = false;
      tilesize = 48;
    };
    finder = {
      AppleShowAllExtensions = true;
      AppleShowAllFiles = true;
      FXRemoveOldTrashItems = true;
      FXPreferredViewStyle = "clmv"; # Column view
      ShowExternalHardDrivesOnDesktop = false;
      ShowPathbar = true;
      ShowStatusBar = true;
      NewWindowTarget = "Home";
    };
    NSGlobalDomain = {
      AppleKeyboardUIMode = 3; # Full keyboard control
      ApplePressAndHoldEnabled = false; # Key repeat instead of accents
      InitialKeyRepeat = 10;
      KeyRepeat = 1;
      AppleShowAllExtensions = true;
      NSWindowShouldDragOnGesture = true;
      NSDocumentSaveNewDocumentsToCloud = false;
      "com.apple.swipescrolldirection" = false;
    };
    screencapture = {
      location = "${config.home-manager.users.cabero.home.homeDirectory}/Pictures/Screenshots";
    };
    trackpad = {
      Clicking = true; # Tap to click
      Dragging = true;
      DragLock = true;
    };
  };

  # Fonts
  fonts.packages =
    with pkgs;
    [
      nerd-fonts.jetbrains-mono
      nerd-fonts.fira-code
    ]
    ++ (builtins.filter lib.attrsets.isDerivation (builtins.attrValues pkgs.nerd-fonts));

  environment.systemPath = [
    "/opt/homebrew/bin"
  ];

  # Apps started from the Dock do not inherit the shell PATH, so opencode needs the Claude Code path here
  launchd.user.envVariables.OPENCODE_CLAUDE_PATH = "${config.home-manager.users.cabero.home.profileDirectory}/bin/claude";
}
