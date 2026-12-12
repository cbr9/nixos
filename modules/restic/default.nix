{
  config,
  pkgs,
  lib,
  ...
}:
let
  hostname = config.networking.hostName;
  dataDir = config.my.storage.dataDir;
in
{
  sops.secrets = {
    "restic/password" = { };
    "aws/access-key-id" = { };
    "aws/secret-access-key" = { };
  };

  sops.templates."restic-aws-credentials".content = ''
    AWS_ACCESS_KEY_ID=${config.sops.placeholder."aws/access-key-id"}
    AWS_SECRET_ACCESS_KEY=${config.sops.placeholder."aws/secret-access-key"}
  '';

  services.restic.backups = {
    data = {
      initialize = true;
      paths = lib.mkDefault [ dataDir ];
      backupPrepareCommand = lib.mkIf config.services.postgresql.enable ''
        ${pkgs.sudo}/bin/sudo -u postgres ${config.services.postgresql.package}/bin/pg_dumpall > ${dataDir}/postgresql-backup.sql
      '';
      repository = lib.mkDefault "s3:s3.amazonaws.com/cbr9-archive/backups/${hostname}";
      passwordFile = lib.mkDefault config.sops.secrets."restic/password".path;
      extraOptions = [ "s3.storage-class=STANDARD" ];
      environmentFile = lib.mkDefault config.sops.templates."restic-aws-credentials".path;
      timerConfig = lib.mkDefault {
        OnCalendar = "daily";
        Persistent = true;
      };
      pruneOpts = [
        "--keep-daily 7"
        "--keep-weekly 12"
        "--keep-monthly 6"
      ];
    };
  };
  environment.systemPackages = [
    pkgs.restic
    pkgs.ssh-to-age
  ];
}
