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
    sops.secrets."nextcloud/admin-pass" = {
      owner = "nextcloud";
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.home} 0750 nextcloud nextcloud -"
    ];

    services.nextcloud = {
      package = pkgs.nextcloud33;
      home = lib.mkDefault "/data/nextcloud";
      config = {
        dbtype = "pgsql";
        adminpassFile = lib.mkDefault config.sops.secrets."nextcloud/admin-pass".path;
      };
      database.createLocally = true;
    };

    services.postgresql = {
      dataDir = lib.mkDefault "/data/postgresql/${config.services.postgresql.package.psqlSchema}";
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
