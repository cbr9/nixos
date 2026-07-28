{ config, pkgs, ... }:
let
  ledger = "/data/cabero/Code/ledger";
  main = "${ledger}/main.beancount";
  tailscaleServeConfig = pkgs.writeText "fava-tailscale-serve.json" (
    builtins.toJSON {
      version = "0.0.1";
      endpoints = {
        "tcp:443" = "http://127.0.0.1:5000";
      };
    }
  );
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
      ExecStart = "${favaEnv}/bin/fava --port 5000 --host 127.0.0.1 ${main}";
      Restart = "always";
      RestartSec = "10s";

      # Hardening Options
      User = "cabero";
      PrivateTmp = true;
      ProtectSystem = "full";
      ReadWritePaths = [ ledger ];
    };
  };

  # Allow naboo itself to reach fava.fin-gopher.ts.net — the TailVIP DNS entry
  # is only distributed to other tailnet peers, not the service host itself.
  networking.hosts."127.0.0.1" = [ "fava.fin-gopher.ts.net" ];

  # 3. Systemd Service to expose Fava via Tailscale Serve
  systemd.services.fava-tailscale-serve = {
    description = "Expose Fava over Tailscale Serve";
    after = [
      "fava.service"
      "tailscaled.service"
    ];
    wants = [
      "fava.service"
      "tailscaled.service"
    ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve set-config --service=svc:fava ${tailscaleServeConfig}";
      ExecStop = "${pkgs.tailscale}/bin/tailscale serve reset";
    };
  };
}
