{ ... }:
{
  programs.zellij = {
    enable = true;
  };
  home.shellAliases.zj = "zellij";

  xdg.configFile."zellij/config.kdl".source = ./config.kdl;
}
