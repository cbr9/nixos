{
  pkgs,
  isDarwin ? false,
  isNixos ? false,
  config,
  ...
}:
{
  home-manager.users.cabero = {
    home.sessionVariables = {
      TERMINAL = "ghostty";
    };
    programs.ghostty = {
      enable = true;
      systemd.enable = isNixos;
      enableFishIntegration = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
      package = if isDarwin then pkgs.ghostty-bin else pkgs.ghostty;

      settings = rec {
        theme = "Gruvbox Dark";
        command = "${config.home-manager.users.cabero.programs.fish.package}/bin/fish --login --interactive";
        font-size = 15;
        font-family = "SauceCodePro NF";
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
        shell-integration = "fish";
        keybind =
          let
            super_t_action =
              if config.home-manager.users.cabero.programs.zellij.enableFishIntegration then
                "unbind"
              else if window-decoration == "none" then
                "new_window"
              else
                "new_tab"; # ghostty doesn't support tabs when decorations are disabled
          in
          [
            "super+ctrl+arrow_down=resize_split:down,25"
            "super+ctrl+arrow_left=resize_split:left,25"
            "super+ctrl+arrow_right=resize_split:right,25"
            "super+ctrl+arrow_up=resize_split:up,25"
            "super+t=${super_t_action}"
            "global:super+enter=new_window"
          ];
      };
    };
  };
}
