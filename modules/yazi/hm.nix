{
  pkgs,
  lib,
  config,
  ...
}:
let
  sshHosts = config.programs.ssh.settings;

  agent = lib.get1PasswordAgent {
    enable = config.my.onePassword.enable;
    isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
    homeDir = config.home.homeDirectory;
  };

  # Filter out wildcard hosts (containing * or ?)
  isWildcard = name: lib.hasInfix "*" name || lib.hasInfix "?" name;
  filteredHosts = lib.filterAttrs (name: _: !isWildcard name) sshHosts;

  # programs.ssh.settings uses raw ssh_config keys (HostName, User, Port)
  getOpt =
    hostConfig: key: default:
    let
      data = hostConfig.data or { };
      value = data.${key} or null;
    in
    if value != null then value else default;

  hostToKeybinding =
    name: hostConfig:
    let
      host = getOpt hostConfig "HostName" name;
    in
    {
      on = [
        "g"
        "s"
        (builtins.substring 0 1 name)
      ];
      run = "cd sftp://${name}/";
      desc = "${host}";
    };

  hostToVfs =
    name: hostConfig:
    lib.nameValuePair name {
      host = getOpt hostConfig "HostName" name;
      user = getOpt hostConfig "User" config.my.user.name;
      port = getOpt hostConfig "Port" 22;
      identity_agent = agent;
    };

  dynamicKeymaps = lib.mapAttrsToList hostToKeybinding filteredHosts;
  vfsSettings.sftp = lib.listToAttrs (lib.mapAttrsToList hostToVfs filteredHosts);

in
{
  imports = [
    ./plugins
    ./settings.nix
    ./keymap.nix
  ];

  home.packages = with pkgs; [
    exiftool
  ];

  home.file.".config/yazi/vfs.toml".source = (pkgs.formats.toml { }).generate "vfs.toml" vfsSettings;

  programs.yazi = {
    enable = true;
    initLua = ./init.lua;
    keymap.mgr.prepend_keymap = dynamicKeymaps;
  };
}
