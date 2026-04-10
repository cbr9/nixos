{ pkgs, ... }:
{
  programs.nh = {
    enable = true;
    package = pkgs.nh;
    clean.enable = true;
  };
}
