{
  config,
  pkgs,
  lib,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  userAutoload =
    if isDarwin then "Library/Application Support/nushell/autoload" else ".config/nushell/autoload";
  agent = lib.get1PasswordAgent {
    enable = config.my.onePassword.enable;
    inherit isDarwin;
    homeDir = config.home.homeDirectory;
  };
  expandShellVars =
    v:
    if builtins.isString v then
      builtins.replaceStrings [ "$HOME" "$USER" ] [ config.home.homeDirectory config.home.username ] v
    else
      v;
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
    environmentVariables = lib.mapAttrs (_: expandShellVars) config.home.sessionVariables;
    loadSessionVariables = true;
    extraEnv =
      lib.optionalString (config.home.sessionPath != [ ]) (
        let
          pathEntries = map expandShellVars config.home.sessionPath;
        in
        # nu
        ''
          $env.PATH = ($env.PATH | prepend [${lib.concatMapStringsSep " " (p: ''"${p}"'') pathEntries}])
        ''
      )
      +
        lib.optionalString (agent != "") # nu
          ''
            # Point SSH_AUTH_SOCK to the 1Password agent unless already set to a non-launchd socket
            if not ("SSH_AUTH_SOCK" in $env) or ($env.SSH_AUTH_SOCK | str contains "com.apple.launchd") {
                $env.SSH_AUTH_SOCK = "${agent}"
            }
          '';
  };
}
