{ ... }:
{
  programs.zellij = {
    enable = true;
    enableFishIntegration = true;
    exitShellOnExit = false;
  };
  home.shellAliases.zj = "zellij";

  xdg.configFile."zellij/config.kdl".source = ./config.kdl;
}
