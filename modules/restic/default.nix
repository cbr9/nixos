{
  config,
  lib,
  ...
}:
let
  cfg = config.services.restic.backups.data;
  hostname = config.networking.hostName;
in
{
  config = lib.mkIf (cfg.paths != [ ]) {
    sops.secrets = {
      "restic/password" = { };
      "restic/aws-access-key-id" = { };
      "restic/aws-secret-access-key" = { };
    };

    sops.templates."restic-s3-credentials".content = ''
      AWS_ACCESS_KEY_ID=${config.sops.placeholder."restic/aws-access-key-id"}
      AWS_SECRET_ACCESS_KEY=${config.sops.placeholder."restic/aws-secret-access-key"}
    '';

    services.restic.backups.data = {
      repository = lib.mkDefault "s3://cbr9-archive/backups/${hostname}";
      passwordFile = lib.mkDefault config.sops.secrets."restic/password".path;
      environmentFile = lib.mkDefault config.sops.templates."restic-s3-credentials".path;
      timerConfig = lib.mkDefault {
        OnCalendar = "daily";
        Persistent = true;
      };
      pruneOpts = [
        "--keep-daily 7"
        "--keep-weekly 4"
        "--keep-monthly 3"
      ];
    };
  };
}
