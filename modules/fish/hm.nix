{
  config,
  pkgs,
  lib,
  ...
}:
let
  agent = lib.get1PasswordAgent {
    enable = config.my.onePassword.enable;
    isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
    homeDir = config.home.homeDirectory;
  };
in
{
  home.file = {
    ".config/fish/themes".source = ./themes;
  };

  programs.fish = {
    enable = true;
    package = pkgs.fish;
    generateCompletions = true;

    # abbreviations
    preferAbbrs = true;
    shellAbbrs = {
      gp = "git push";
    };

    # keybindings
    binds = {
      "ctrl-e".command = "edit_command_buffer";
      "ctrl-w" = lib.mkIf config.programs.yazi.enable {
        command = "set old_tty (stty -g); stty sane; ${config.programs.yazi.shellWrapperName}; stty $old_tty";
        repaint = true;
      };
      "alt-l".command = "accept-autosuggestion";
    };

    shellInit =
      let
        HOME = "${config.home.homeDirectory}";
      in
      # fish
      ''
        # Check if SSH_AUTH_SOCK is unset (we are in not in an SSH session) OR if it points to the default macOS launchd listener
        # then point it to the local 1Password agent socket.
        ${
          lib.optionalString (agent != "") ''
            if not set -q SSH_AUTH_SOCK; or string match -q "/private/tmp/com.apple.launchd*/Listeners" "$SSH_AUTH_SOCK"
                set -gx SSH_AUTH_SOCK "${agent}"
            end
          ''
        }     

        set -g fish_greeting ""

        fish_config theme choose "fish default"
        set -gx fish_cursor_visual block
        set -gx fish_color_command blue
        set -gx fish_color_autosuggestion 555

        set -gx fish_pager_color_selected_background --background=brblack

        if test -f ${HOME}/.nix-profile/etc/profile.d/nix.fish
          source ${HOME}/.nix-profile/etc/profile.d/nix.fish
        end

        if test -f ${HOME}/.config/op/plugins.sh
          source ${HOME}/.config/op/plugins.sh
        end
      '';

    plugins = with pkgs; [
      {
        # text expansions
        name = "puffer";
        src = fishPlugins.puffer.src;
      }
      {
        # text expansions
        name = "autopair";
        src = fishPlugins.autopair.src;
      }
    ];
  };
}
