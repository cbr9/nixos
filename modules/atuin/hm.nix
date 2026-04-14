{ pkgs, ... }:
{
  programs.atuin = {
    enable = true;
    package = pkgs.atuin;
    daemon.enable = false;
    enableNushellIntegration = true;
    flags = [
      "--disable-up-arrow"
    ];
  };
}
