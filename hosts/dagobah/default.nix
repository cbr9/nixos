{
  pkgs,
  config,
  ...
}:
let
  work = "${import ../../lib/work-src.nix}";
  ocServer = config.home-manager.users.${config.my.user.name}.programs.openchamber.opencodeServer;
in
{
  my = {
    host.flakePath = "/Users/cabero/Code/nixos";
    profiles = {
      desktop.enable = true;
    };
  };
  imports = import ../../modules/common-system-modules.nix ++ [
    ../../modules/1password
    ../../modules/fonts
    ../../modules/homebrew
    (import "${work}/profiles/work/darwin.nix")
  ];

  home-manager.users.${config.my.user.name} = {
    imports = [
      (import "${work}/profiles/work/desktop-hm.nix")
      ../../profiles/desktop/hm.nix
    ];

    programs.openchamber.enable = true;
  };

  environment.systemPackages = [ pkgs.tailscale ];
  # Set your system.stateVersion - this should be specific to your darwin setup
  system.stateVersion = 4;
  system.primaryUser = config.my.user.name;

  # Match existing Nix installation GID
  ids.gids.nixbld = 350;

  # Command Line Tools (CLT)
  # You might need to enable this if your macOS system needs them, refer to nix-darwin docs
  # programs.command-line-tools.enable = true;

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
      location = "/Users/${config.my.user.name}/Pictures/Screenshots";
    };
    trackpad = {
      Clicking = true; # Tap to click
      Dragging = true;
      DragLock = true;
    };
    CustomUserPreferences = {
      "com.apple.NetworkBrowser".DisableAirDrop = true;
    };
  };

  # Keep awdl0 (AirDrop/Handoff Wi-Fi off-channel scanning) down to prevent
  # periodic Wi-Fi latency/jitter spikes during Moonlight game streaming.
  launchd.daemons.disable-awdl = {
    serviceConfig = {
      ProgramArguments = [
        "/sbin/ifconfig"
        "awdl0"
        "down"
      ];
      RunAtLoad = true;
      StartInterval = 5;
    };
  };

  environment.systemPath = [
    "/opt/homebrew/bin"
  ];

  # Apps started from the Dock do not inherit the shell PATH, so opencode needs
  # the Claude Code path and OpenChamber needs the external OpenCode server vars here.
  launchd.user.envVariables = {
    OPENCODE_CLAUDE_PATH = "/etc/profiles/per-user/${config.my.user.name}/bin/claude";
    OPENCODE_HOST = "http://${ocServer.host}:${toString ocServer.port}";
    OPENCODE_SKIP_START = "true";
  };
}
