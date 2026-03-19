{ config, ... }:
{
  imports = [
    ../../../modules/tailscale
  ];

  sops.secrets."wifi/password" = {
    owner = "root";
    group = "root";
    mode = "0400";
  };

  networking.networkmanager = {
    enable = true;

    wifi.powersave = false;
    ensureProfiles = {
      environmentFiles = [
        config.sops.secrets."wifi/password".path
      ];

      profiles =
        let
          wifi = "Mandalore";
          token = "::100"; # I need this because stupid Fritz!Box will only let me specify one ipv6 address
        in
        {
          ${wifi} = {
            connection = {
              id = wifi;
              type = "wifi";
              autoconnect = true;
            };
            wifi = {
              ssid = wifi;
              mode = "infrastructure";
            };
            wifi-security = {
              key-mgmt = "wpa-psk";
              psk = "$password";
            };
            ipv6 = {
              method = "auto";
              addr-gen-mode = "eui64";
              token = token;
            };
          };
        };
    };
  };

  networking = {
    iproute2.enable = true;
    enableIPv6 = true;
    dhcpcd.enable = true;
  };

  services.taildrop = {
    enable = true;
    directory = "/data/cabero/Downloads/Taildrop";
  };
}
