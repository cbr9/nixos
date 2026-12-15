{
  inputs,
  config,
  ...
}:
{
  nix-homebrew = {
    enable = true;
    enableRosetta = true;
    user = config.my.user.name;
    autoMigrate = true;
    mutableTaps = false;
    taps = {
      "homebrew/homebrew-core" = inputs.homebrew-core;
      "homebrew/homebrew-cask" = inputs.homebrew-cask;
    };
  };

  homebrew = {
    enable = true;
    taps = builtins.attrNames config.nix-homebrew.taps;
    enableBashIntegration = true;
    enableFishIntegration = true;
    enableZshIntegration = true;
    onActivation = {
      autoUpdate = true;
    };
    brews = [
      "ffmpeg"
    ];
    casks = [
      "rectangle" # Window management
      "zotero"
      "google-chrome"
      "vlc"
      "ghostty"
      "visual-studio-code"
      "opencode-desktop"
      "spotify"
      "keymapp"
      "inkscape"
      "raycast"
      "alt-tab"
      "betterdisplay"
      "jetbrains-toolbox"
      "moonlight"
    ];
  };
}
