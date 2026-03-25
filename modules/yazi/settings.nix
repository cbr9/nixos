{
  pkgs,
  lib,
  isNixos ? false,
  isDarwin ? false,
  nixosConfig ? null,
  ...
}:
{
  programs.yazi.settings = {
    plugin = {
      prepend_fetchers = [
        {
          id = "git";
          name = "*";
          run = "git";
        }
        {
          id = "git";
          name = "*/";
          run = "git";
        }
      ];
    };
    opener = {
      edit = [
        {
          run = "${pkgs.helix}/bin/hx %S";
          block = true;
          desc = "Helix";
        }
      ];
      play = [
        {
          run = "${if isDarwin then pkgs.vlc-bin-universal else pkgs.vlc}/bin/vlc %S";
          orphan = true;
          desc = "VLC";
        }
      ];
    }
    // lib.optionalAttrs isNixos {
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
          name = "*.html";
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
          mime = "application/json";
          use = "edit";
        }
        {
          name = "*.toml";
          use = "edit";
        }
        {
          name = "*.xml";
          use = "edit";
        }
        {
          name = "*.txt";
          use = "edit";
        }
        {
          name = "*.nu";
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
