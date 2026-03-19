{ config, ... }:
{
  networking.firewall.allowedTCPPorts = [ config.services.adguardhome.settings.dns.port ];
  networking.firewall.allowedUDPPorts = [ config.services.adguardhome.settings.dns.port ];

  services.adguardhome = {
    enable = true;
    openFirewall = true;
    mutableSettings = false;
    settings = {
      parental_enabled = true;
      safe_search = {
        enabled = true;
      };
      http = {
        address = "[::]:3000";
      };
      dns = {
        bind_hosts = [
          "::"
          "0.0.0.0"
        ];
        port = 53;
        upstream_dns = [
          "https://dns.mullvad.net/dns-query"
        ];
        bootstrap_dns = [
          "1.1.1.1"
          "8.8.8.8"
        ];
        blocking_mode = "nxdomain";
      };
      filtering = {
        protection_enabled = true;
        filtering_enabled = true;
      };

      filters =
        map
          (url: {
            enabled = true;
            url = url;
          })
          [
            "https://adguardteam.github.io/HostlistsRegistry/assets/filter_9.txt" # The Big List of Hacked Malware Web Sites
            "https://adguardteam.github.io/HostlistsRegistry/assets/filter_11.txt" # malicious url blocklist
            "https://adguardteam.github.io/HostlistsRegistry/assets/filter_1.txt" # AdGuard DNS filter
            "https://adguardteam.github.io/HostlistsRegistry/assets/filter_2.txt" # AdAway Default Blocklist
            "https://nsfw.oisd.nl/"
          ];
    };
  };
}
