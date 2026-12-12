{
  pkgs,
  config,
  lib,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  isNixos = config.my.host.configType == "nixosConfigurations";
  isDesktop = config.my.profiles.desktop.enable;
in
{
  programs.yazi.settings = {
    plugin = {
      prepend_fetchers = [
        {
          url = "*";
          run = "git";
          group = "git";
        }
        {
          url = "*/";
          run = "git";
          group = "git";
        }
      ];
    };
    opener = {
      edit = [
        {
          run = "${config.programs.helix.package}/bin/hx %S";
          block = true;
          desc = "Helix";
        }
      ];
    }
    // lib.optionalAttrs isDesktop {
      play = [
        {
          run = "${if isDarwin then pkgs.vlc-bin-universal else pkgs.vlc}/bin/vlc %S";
          orphan = true;
          desc = "VLC";
        }
      ];
    }
    // lib.optionalAttrs (isDesktop && isNixos) {
      image = [
        {
          run = "${pkgs.loupe}/bin/loupe %S";
          orphan = true;
          desc = "Loupe";
          for = "linux";
        }
      ];
    };

    open = {
      prepend_rules = [
        {
          mime = "text/*";
          use = "edit";
        }
        {
          mime = "application/json";
          use = "edit";
        }

        # Multiple editers for a single rule
        {
          url = "*.html";
          use = [
            "browser"
            "edit"
          ];
        }
        {
          mime = "image/*";
          use = "image";
        }
        {
          mime = "video/*";
          use = "play";
        }
        {
          mime = "audio/*";
          use = [
            "audio"
            "play"
          ];
        }
        {
          url = "*.toml";
          use = "edit";
        }
        {
          url = "*.xml";
          use = "edit";
        }
        {
          url = "*.txt";
          use = "edit";
        }
        {
          url = "*.nu";
          use = "edit";
        }
      ];
      append_rules = [
        {
          mime = "video/*";
          use = "play";
        }
        {
          mime = "audio/*";
          use = "play";
        }
      ];
    };
  };
}
