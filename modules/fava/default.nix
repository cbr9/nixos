{
  config,
  pkgs,
  ...
}:
let
  user = config.my.user.name;
  ledger = "${config.my.storage.dataDir}/${user}/Code/ledger";
  main = "${ledger}/main.beancount";
  favaPort = 5001;
  proxyPort = 5000;
  favaEnv = pkgs.python3.withPackages (ps: [
    ps.fava
    ps.fava-dashboards
  ]);
in
{
  sops.secrets."fava/htpasswd" = {
    owner = config.services.nginx.user;
    group = config.services.nginx.group;
    mode = "0440";
  };

  systemd.services.fava = {
    description = "Fava Web Interface for Beancount";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];

    environment = {
      # Pass environment variables if needed
      BEANCOUNT_FILE = main;
    };

    serviceConfig = {
      ExecStart = "${favaEnv}/bin/fava --port ${toString favaPort} --host 127.0.0.1 ${main}";
      Restart = "always";
      RestartSec = "10s";

      User = user;
      PrivateTmp = true;
      ProtectSystem = "full";
      ReadWritePaths = [ ledger ];
    };
  };

  services.nginx = {
    enable = true;
    virtualHosts."fava" = {
      listen = [
        {
          addr = "0.0.0.0";
          port = proxyPort;
        }
      ];
      locations."/" = {
        proxyPass = "http://127.0.0.1:${toString favaPort}";
        recommendedProxySettings = false;
        extraConfig = ''
          auth_basic "Fava";
          auth_basic_user_file ${config.sops.secrets."fava/htpasswd".path};
          proxy_set_header Host 127.0.0.1;
        '';
      };
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ proxyPort ];
}
