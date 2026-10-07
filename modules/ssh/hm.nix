{
  lib,
  isDarwin,
  osConfig,
  config,
  ...
}:
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*" = {
        IdentityAgent = "\"${
          lib.get1PasswordAgent {
            inherit osConfig isDarwin;
            homeDir = config.home.homeDirectory;
          }
        }\"";
      };
      naboo = {
        User = "cabero";
        HostName = "naboo";
        ForwardAgent = true;
      };
      endor = {
        User = "cabero";
        HostName = "endor";
        ForwardAgent = true;
      };
    };
  };
}
