{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.services.nextcloud;
in
{
  config = lib.mkIf cfg.enable {
    services.nextcloud = {
      package = pkgs.nextcloud33;
      home = lib.mkDefault "/data/nextcloud";
      config = {
        dbtype = "pgsql";
        adminpassFile = lib.mkDefault "${cfg.home}/admin-pass";
      };
      database.createLocally = true;
      configureRedis = true;
      settings = {
        default_phone_region = "DE";
      };
    };

    networking.firewall.allowedTCPPorts = [
      80
      443
    ];
  };
}
