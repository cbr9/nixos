{ pkgs, ... }:
{
  programs.steam.enable = true;

  programs.gamescope.enable = true;

  # Xbox controller driver
  hardware.xpadneo.enable = true;

  # Game streaming host (Wayland/Niri KMS capture + firewall ports + LAN discovery)
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
  };
  services.avahi.publish = {
    enable = true;
    userServices = true;
  };

  environment.systemPackages = [
    pkgs.moonlight-qt
  ];
}
