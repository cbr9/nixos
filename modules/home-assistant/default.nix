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
    customComponents = with pkgs.home-assistant-custom-components; [
      dreo
    ];
    extraComponents = [
      "tplink_tapo"
      "tplink"
      "switchbot"
      "emulated_kasa"
      "tuya"
      "google"
      "androidtv_remote"
      "androidtv"
      "google_assistant"
      "google_assistant_sdk"
      "otbr"
      "ipp"
      "group"
    ];
    extraPackages =
      python3Packages: with python3Packages; [
        switchbot-api
        plugp100
        pychromecast
        pytapo
        gtts
        pymetno
      ];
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
