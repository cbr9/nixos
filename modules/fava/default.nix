{ pkgs, ... }:
let
  ledger = "/data/cabero/Code/ledger";
  main = "${ledger}/main.beancount";
  favaEnv = pkgs.python3.withPackages (ps: [
    ps.fava
    ps.fava-dashboards
  ]);
in
{
  systemd.services.fava = {
    description = "Fava Web Interface for Beancount";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];

    environment = {
      # Pass environment variables if needed
      BEANCOUNT_FILE = main;
    };

    serviceConfig = {
      ExecStart = "${favaEnv}/bin/fava --port 5000 --host 0.0.0.0 ${main}";
      Restart = "always";
      RestartSec = "10s";

      User = "cabero";
      PrivateTmp = true;
      ProtectSystem = "full";
      ReadWritePaths = [ ledger ];
    };
  };
}
