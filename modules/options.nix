{ lib, ... }:
{
  options.flakePath = lib.mkOption {
    type = lib.types.str;
    description = "Path to the flake directory on this host";
  };

  options.wifi = lib.mkOption {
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
}