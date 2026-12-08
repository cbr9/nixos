{
  lib,
  pkgs,
  isDarwin ? false,
  isNixos ? false,
  config,
  ...
}:
{
  home-manager.users.cabero = {
    # The Kitty module also sets TERMINAL; Ghostty wins where it is installed.
    home.sessionVariables.TERMINAL = lib.mkIf isNixos (lib.mkForce (lib.getExe pkgs.ghostty));
    programs.ghostty = {
      enable = true;
      systemd.enable = isNixos;
      enableFishIntegration = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
      # On Darwin, Ghostty is managed via Homebrew cask to avoid the App Management
      # permission requirement (blocked by MDM). Config is still managed here.
      package = if isDarwin then null else pkgs.ghostty;

      settings = {
        theme = "Gruvbox Dark";
        font-size = 15;
        font-family = "GeistMono Nerd Font Mono";
        unfocused-split-opacity = 0.55;
        quit-after-last-window-closed = false;
        window-padding-x = 10;
        window-padding-y = 10;
        mouse-hide-while-typing = true;
        font-thicken = true;
        window-decoration = "auto";
        cursor-style = "block";
        cursor-style-blink = false;
        cursor-click-to-move = true;
        shell-integration-features =
          let
            features = [
              "ssh-terminfo"
              "ssh-env"
              "no-cursor"
            ];
          in
          builtins.concatStringsSep "," features;

        macos-option-as-alt = true;
        keybind = [
          "super+ctrl+arrow_down=resize_split:down,25"
          "super+ctrl+arrow_left=resize_split:left,25"
          "super+ctrl+arrow_right=resize_split:right,25"
          "super+ctrl+arrow_up=resize_split:up,25"
          "super+t=new_tab"
          "global:super+enter=new_window"
        ];
      };
    };
  };
}
