{
  config,
  osConfig ? null,
  pkgs,
  lib,
  isDarwin ? false,
  ...
}:
let
  userAutoload = if isDarwin
    then "Library/Application Support/nushell/autoload"
    else ".config/nushell/autoload";
  agent = lib.get1PasswordAgent {
    inherit osConfig isDarwin;
    homeDir = config.home.homeDirectory;
  };
in
{
  home.file = (
    (lib.createSymlinksForDirectory {
      sourceDir = ./nuutils;
      targetRelativePath = userAutoload;
    })
    // (lib.createSymlinksForDirectory {
      sourceDir = ./config;
      targetRelativePath = userAutoload;
    })
  );

  # Install carapace but let completers.nu wire it up manually
  programs.carapace = {
    enable = true;
    enableNushellIntegration = false;
  };

  programs.nushell = {
    enable = true;
    extraEnv = lib.optionalString (agent != "") ''
      # Point SSH_AUTH_SOCK to the 1Password agent unless already set to a non-launchd socket
      if not ("SSH_AUTH_SOCK" in $env) or ($env.SSH_AUTH_SOCK | str contains "com.apple.launchd") {
          $env.SSH_AUTH_SOCK = "${agent}"
      }
    '';
  };
}
