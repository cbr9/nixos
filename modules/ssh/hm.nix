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
    settings =
      lib.optionalAttrs (agent != "") {
        # Prefer a forwarded agent in remote SSH sessions over the local 1Password socket.
        "Match host * exec \"test -n \\\"$SSH_CONNECTION\\\" && test -S \\\"$SSH_AUTH_SOCK\\\"\"" = {
          IdentityAgent = "SSH_AUTH_SOCK";
        };
        "*" = {
          IdentityAgent = "\"${agent}\"";
        };
      };
  };
}
