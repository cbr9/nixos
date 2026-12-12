lib: rec {
  # Platform detection helpers
  isDarwin = system: lib.hasSuffix "-darwin" system;
  isLinux = system: lib.hasSuffix "-linux" system;

  # Returns the 1Password SSH agent socket path, or "" if 1Password is not enabled
  get1PasswordAgent =
    {
      osConfig ? null,
      homeDir,
      isDarwin ? false,
    }:
    let
      cfg = if osConfig != null then osConfig.programs._1password else null;
    in
    if cfg != null && cfg.enable && isDarwin then
      "${homeDir}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
    else if cfg != null && cfg.enable then
      "${homeDir}/.1password/agent.sock"
    else
      "";

  getFilesFromDir =
    dir:
    builtins.filter (name: builtins.isPath (dir + "/${name}")) (
      builtins.attrNames (builtins.readDir dir)
    );

  createSymlinksForDirectory =
    { sourceDir, targetRelativePath }:
    builtins.listToAttrs (
      builtins.map (file: {
        name = "${targetRelativePath}/${file}"; # Construct the full target path
        value = {
          source = "${sourceDir}/${file}"; # Construct the full source path
          force = true;
        };
      }) (getFilesFromDir sourceDir)
    );
}
