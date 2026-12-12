{
  lib,
  pkgs,
  config,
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
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*" = lib.optionalAttrs (agent != "") {
        IdentityAgent = "\"${agent}\"";
      };
    };
  };
}
