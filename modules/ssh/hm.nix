{
  lib,
  isDarwin,
  osConfig,
  config,
  ...
}:
let
  agent = lib.get1PasswordAgent {
    inherit osConfig isDarwin;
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
