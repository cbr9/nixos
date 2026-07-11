{
  pkgs,
  lib,
  config,
  isLinux ? false,
  isDarwin ? false,
  ...
}:
lib.recursiveUpdate
  {
    users.users.cabero = {
      shell = pkgs.nushell;
    }
    // lib.optionalAttrs isLinux {
      createHome = true;
      isNormalUser = true;
      linger = true;
      extraGroups = [
        "input"
        "wheel"
        "media"
        "fuse"
        "plugdev"
        "seat"
        "scanner"
        "lp"
        "networkmanager"
      ];
    }
    // lib.optionalAttrs isDarwin {
      name = "cabero";
      home = "/Users/cabero";
    };

    home-manager.users.cabero = {
      home.username = "cabero";
      home.homeDirectory =
        if isDarwin then
          "/Users/${config.home-manager.users.cabero.home.username}"
        else
          "/home/${config.home-manager.users.cabero.home.username}";
      home.stateVersion = "26.05";
      home.pointerCursor = {
        enable = isLinux;
        package = pkgs.adwaita-icon-theme;
        name = "Adwaita";
        gtk.enable = true;
        x11.enable = true;
        size = 24;
      };
      programs.home-manager.enable = true;
    };
  }
  (
    lib.optionalAttrs isLinux {
      users.mutableUsers = true;
      services.pcscd.enable = true;
    }
  )
