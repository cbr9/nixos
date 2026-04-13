{ ... }:
{
  programs.zellij = {
    enable = true;
    enableFishIntegration = true;
    exitShellOnExit = true;
  };
  home.shellAliases.zj = "zellij";
}
