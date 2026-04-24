{ pkgs, ... }:
{
  programs.nh = {
    enable = true;
    package = pkgs.stable.nh;
    clean.enable = true;
  };
}
