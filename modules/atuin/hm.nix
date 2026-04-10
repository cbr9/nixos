{ pkgs, ... }:
{
  programs.atuin = {
    enable = true;
    package = pkgs.atuin;
    daemon.enable = false;
    flags = [
      "--disable-up-arrow"
    ];
  };
}
