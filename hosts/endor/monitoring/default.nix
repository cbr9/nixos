{
  config,
  pkgs,
  ...
}:
let
  prometheusPort = 9090;
  grafanaPort = 3000;
  fanMetricsPort = config.services.fan-control.metricsPort;
  secretKeyFile = "${config.services.grafana.dataDir}/secret-key";
in
{
  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = prometheusPort;
    retentionTime = "30d";
    extraFlags = [
      "--storage.tsdb.retention.size=256MB"
    ];
    scrapeConfigs = [
      {
        job_name = "fan-control";
        scrape_interval = "1s";
        scrape_timeout = "1s";
        static_configs = [
          {
            targets = [ "127.0.0.1:${toString fanMetricsPort}" ];
            labels.instance = config.networking.hostName;
          }
        ];
      }
    ];
  };

  # Grafana is reachable over Tailscale (tailscale0 is a trusted interface in
  # modules/tailscale) at http://endor:3000, and blocked on LAN/Wi-Fi by the
  # default NixOS firewall.
  services.grafana = {
    enable = true;
    settings = {
      server = {
        http_addr = "0.0.0.0";
        http_port = grafanaPort;
        domain = config.networking.hostName;
      };
      "auth.anonymous" = {
        enabled = true;
        org_role = "Viewer";
      };
      security.secret_key = "$__file{${secretKeyFile}}";
      dashboards.default_home_dashboard_path = "${./dashboards}/endor-thermals.json";
      analytics = {
        reporting_enabled = false;
        check_for_updates = false;
      };
    };

    provision = {
      enable = true;
      datasources.settings.datasources = [
        {
          name = "Prometheus";
          type = "prometheus";
          uid = "prometheus";
          access = "proxy";
          url = "http://127.0.0.1:${toString prometheusPort}";
          isDefault = true;
          editable = false;
        }
      ];

      dashboards.settings.providers = [
        {
          name = "Endor";
          options.path = ./dashboards;
          disableDeletion = true;
        }
      ];
    };
  };

  systemd.services.grafana.preStart = ''
    if [ ! -s "${secretKeyFile}" ]; then
      umask 0077
      ${pkgs.openssl}/bin/openssl rand -base64 32 | tr -d '\n' > "${secretKeyFile}"
    fi
  '';
}
