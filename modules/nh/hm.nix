{ pkgs, ... }:
{
  programs.nh = {
    enable = true;
    package = pkgs.unstable.nh;
    clean.enable = true;
  };
}
