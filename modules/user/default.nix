{
  pkgs,
  lib,
  config,
  system,
  ...
}:
let
  isLinux = lib.hasSuffix "-linux" system;
  isDarwin = lib.hasSuffix "-darwin" system;
  user = config.my.user.name;
in
lib.recursiveUpdate
  {
    users.users.${user} = {
      shell = pkgs.fish;
    }
    // lib.optionalAttrs isLinux {
      createHome = true;
      isNormalUser = true;
      linger = true;
      extraGroups = [
        "input"
        "wheel"
        "fuse"
      ];
    }
    // lib.optionalAttrs isDarwin {
      name = user;
      home = "/Users/${user}";
    };
  }
  (
    lib.optionalAttrs isLinux {
      users.mutableUsers = true;
    }
  )
