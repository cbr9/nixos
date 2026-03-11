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
      configureRedis = true;
      home = lib.mkDefault "/data/nextcloud";
      config = {
        dbtype = "pgsql";
        adminpassFile = lib.mkDefault config.sops.secrets."nextcloud/admin-pass".path;
      };
      settings = {
        default_phone_region = "DE";
      };
      database.createLocally = true;
    };

    services.postgresql = {
      dataDir = lib.mkForce "/data/postgresql/${config.services.postgresql.package.psqlSchema}";
      package = pkgs.postgresql;
    };

    networking.firewall.allowedTCPPorts = [
      80
      443
    ];
  };
}
