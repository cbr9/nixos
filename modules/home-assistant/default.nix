{ config, pkgs, ... }:
{
  services.home-assistant = {
    enable = true;
    package = pkgs.stable.home-assistant;
    configDir = "/data/home-assistant/";
    configWritable = false;
    config = {
      default_config = { };
    };
    openFirewall = true;
  };

  environment.systemPackages = with pkgs; [
    python3Packages.switchbot-api
    python3Packages.plugp100
    python3Packages.pychromecast
    python3Packages.pytapo
    python3Packages.gtts
    python3Packages.pymetno
  ];
}