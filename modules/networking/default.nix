{ config, lib, ... }:
{
  imports = [
    ../tailscale
  ];

  sops.secrets.${config.my.wifi.password} = {
    owner = "root";
    group = "root";
    mode = "0400";
  };

  networking.networkmanager = {
    enable = true;

    wifi.powersave = false;
    ensureProfiles = {
      environmentFiles = [
        config.sops.secrets.${config.my.wifi.password}.path
      ];

      profiles =
        let
          wifi = config.my.wifi;
        in
        {
          ${wifi.ssid} = {
            connection = {
              id = wifi.ssid;
              type = "wifi";
              autoconnect = true;
            };
            wifi = {
              ssid = wifi.ssid;
              mode = "infrastructure";
            };
            wifi-security = {
              key-mgmt = "wpa-psk";
              psk = "$password";
            };
            ipv6 = {
              method = "auto";
              addr-gen-mode = "eui64";
              token = wifi.ipv6Token;
            };
          };
        };
    };
  };

  users.users.${config.my.user.name}.extraGroups = [ "networkmanager" ];

  networking.iproute2.enable = true;
  networking.enableIPv6 = true;
  networking.dhcpcd.enable = true;

  services.taildrop = {
    enable = true;
    directory = lib.mkDefault "${config.my.storage.dataDir}/${config.my.user.name}/Downloads/Taildrop";
  };
}
