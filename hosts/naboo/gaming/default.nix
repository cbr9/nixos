{ pkgs, ... }:
{
  programs.steam.enable = true;

  programs.gamescope.enable = true;
  environment.systemPackages = [ pkgs.gamescope ];

  # Xbox controller driver
  hardware.xpadneo.enable = true;
}
