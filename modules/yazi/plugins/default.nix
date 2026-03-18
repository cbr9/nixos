{ pkgs, ... }:
{
  programs.yazi.plugins = with pkgs.yaziPlugins; {
    inherit smart-filter dupes git;
    parent-arrow = ./parent-arrow.yazi;
  };
}
