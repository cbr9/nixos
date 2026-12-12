{
  lib,
  inputs,
  config,
  isLinux ? false,
  isNixos ? false,
  isDarwin ? false,
  ...
}:
{
  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "backup";
  home-manager.extraSpecialArgs = {
    flakePath = config.my.host.flakePath;
    inherit
      inputs
      isLinux
      isNixos
      isDarwin
      ;
  };

  home-manager.sharedModules = [
    inputs.nix-index-database.homeModules.nix-index
    inputs.sops-nix.homeManagerModules.sops
    ../options/common.nix
    {
      my = {
        user = {
          name = lib.mkDefault config.my.user.name;
          fullName = lib.mkDefault config.my.user.fullName;
          email = lib.mkDefault config.my.user.email;
          signingKey = lib.mkDefault config.my.user.signingKey;
        };
        host = {
          name = lib.mkDefault config.my.host.name;
          configType = lib.mkDefault config.my.host.configType;
          flakePath = lib.mkDefault config.my.host.flakePath;
        };
        profiles = {
          personal.enable = lib.mkDefault config.my.profiles.personal.enable;
          work.enable = lib.mkDefault config.my.profiles.work.enable;
          desktop.enable = lib.mkDefault config.my.profiles.desktop.enable;
        };
        onePassword.enable = lib.mkDefault (
          (config.programs._1password.enable or false) || config.my.onePassword.enable
        );
        theme = {
          name = lib.mkDefault config.my.theme.name;
          cursor = {
            name = lib.mkDefault config.my.theme.cursor.name;
            size = lib.mkDefault config.my.theme.cursor.size;
          };
        };
      };
    }
  ]
  ++ import ./common-hm-modules.nix;
}
