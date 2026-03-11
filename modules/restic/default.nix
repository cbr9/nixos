{
  config,
  pkgs,
  lib,
  ...
}:
let
  hostname = config.networking.hostName;
in
{
  sops.secrets = {
    "restic/password" = { };
    "aws/access-key-id" = { };
    "aws/secret-access-key" = { };
    "gcs/access-key-id" = { };
    "gcs/secret-access-key" = { };
  };

  sops.templates."restic-aws-credentials".content = ''
    AWS_ACCESS_KEY_ID=${config.sops.placeholder."aws/access-key-id"}
    AWS_SECRET_ACCESS_KEY=${config.sops.placeholder."aws/secret-access-key"}
  '';

  sops.templates."restic-gcs-credentials".content = ''
    AWS_ACCESS_KEY_ID=${config.sops.placeholder."gcs/access-key-id"}
    AWS_SECRET_ACCESS_KEY=${config.sops.placeholder."gcs/secret-access-key"}
  '';

  services.restic.backups = {
    data-aws = {
      initialize = true;
      paths = lib.mkDefault [ "/data" ];
      backupPrepareCommand = lib.mkIf config.services.postgresql.enable ''
        ${pkgs.sudo}/bin/sudo -u postgres ${config.services.postgresql.package}/bin/pg_dumpall > /data/postgresql-backup.sql
      '';
      repository = lib.mkDefault "s3:s3.amazonaws.com/cbr9-archive/backups/${hostname}";
      passwordFile = lib.mkDefault config.sops.secrets."restic/password".path;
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

    data-gcs = {
      initialize = true;
      paths = lib.mkDefault [ "/data" ];
      repository = lib.mkDefault "s3:storage.googleapis.com/cbr9-backups/backups/${hostname}";
      backupPrepareCommand = lib.mkIf config.services.postgresql.enable ''
        ${pkgs.sudo}/bin/sudo -u postgres ${config.services.postgresql.package}/bin/pg_dumpall > /data/postgresql-backup.sql
      '';
      passwordFile = lib.mkDefault config.sops.secrets."restic/password".path;
      environmentFile = lib.mkDefault config.sops.templates."restic-gcs-credentials".path;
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
