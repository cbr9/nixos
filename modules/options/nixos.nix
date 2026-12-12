{ lib, ... }:
{
  options.my = {
    storage.dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/data";
      description = "Base directory for persistent host data and services.";
    };

    wifi = lib.mkOption {
      type = lib.types.submodule {
        options = {
          ssid = lib.mkOption {
            type = lib.types.str;
            description = "WiFi network SSID";
          };
          password = lib.mkOption {
            type = lib.types.str;
            description = "WiFi password secret name";
          };
          ipv6Token = lib.mkOption {
            type = lib.types.str;
            description = "IPv6 address token";
          };
        };
      };
      description = "WiFi configuration";
    };
  };
}
