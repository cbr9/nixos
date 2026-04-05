{ pkgs, ... }:
{
  programs.atuin = {
    enable = true;
    package = pkgs.unstable.atuin;
    daemon.enable = false;
    flags = [
      "--disable-up-arrow"
    ];
  };
}
