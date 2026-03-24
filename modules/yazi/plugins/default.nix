{ pkgs, ... }:
{
  programs.yazi.plugins = with pkgs.yaziPlugins; {
    inherit smart-filter git;
    parent-arrow = ./parent-arrow.yazi;
  };
}
