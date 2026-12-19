{
  config,
  pkgs,
  ...
}:
let
  cfg = config.my.services.servarr;
  webPortsList = builtins.concatStringsSep ", " (map toString cfg.webPorts);
  # qBittorrent runs inside the container; the rest run on the host.
  containerPort = 8080;
in
{
  # Create a bridge for the container network.
  networking.bridges.br-media.interfaces = [ ];
  networking.interfaces.br-media.ipv4.addresses = [
    {
      address = "10.100.0.1";
      prefixLength = 24;
    }
  ];

  # Only allow the web UI ports from the container bridge and Tailscale.
  networking.firewall.interfaces.br-media.allowedTCPPorts = cfg.webPorts;
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = cfg.webPorts;

  # Allow DNAT'd traffic to traverse the host between Tailscale and
  # the container bridge, and permit established return traffic back.
  networking.firewall.filterForward = true;
  networking.firewall.extraForwardRules = ''
    iifname "tailscale0" oifname "br-media" tcp dport { ${webPortsList} } accept
    iifname "br-media" oifname "tailscale0" ct state established,related accept
  '';

  # NAT: masquerade container traffic so it can reach the internet
  # (and therefore the Mullvad tunnel endpoint).
  networking.nat = {
    enable = true;
    internalInterfaces = [ "br-media" ];
    externalInterface = cfg.externalInterface;
  };

  # Bypass Tailscale exit node routing for container traffic.
  # Tailscale's exit node uses table 52 at priority 5210. This rule has
  # higher priority (5200) and sends container-sourced packets to the main
  # table so the container's own Mullvad tunnel can reach its endpoints
  # even when a Tailscale Mullvad exit node is active on the host.
  networking.localCommands = ''
    ${pkgs.iproute2}/bin/ip rule add from 10.100.0.0/24 lookup main priority 5200 2>/dev/null || true
  '';

  # Route Tailscale CGNAT range via tailscale0 so DNAT'd reply packets
  # reach Tailscale clients instead of going out the default gateway.
  systemd.services.media-tailscale-route = {
    description = "Add Tailscale CGNAT route for media container replies";
    after = [
      "tailscaled.service"
      "sys-subsystem-net-devices-tailscale0.device"
    ];
    bindsTo = [ "sys-subsystem-net-devices-tailscale0.device" ];
    wantedBy = [
      "multi-user.target"
      "post-resume.target"
    ];
    path = [
      pkgs.iproute2
      pkgs.coreutils
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    # tailscale0 appears as a udev device before tailscaled brings the link UP.
    script = ''
      for _ in $(seq 1 30); do
        if ip route replace 100.64.0.0/10 dev tailscale0 2>/dev/null; then
          exit 0
        fi
        sleep 1
      done
      exec ip route replace 100.64.0.0/10 dev tailscale0
    '';
  };

  networking.nftables = {
    enable = true;
    tables.media-forward = {
      family = "ip";
      content = ''
        chain prerouting {
          type nat hook prerouting priority dstnat;
          # Only qBittorrent lives in the container; DNAT its port there.
          # Host services (Sonarr, Radarr, etc.) bind to 0.0.0.0 and are
          # reached directly via the tailscale0 allowedTCPPorts firewall rule.
          iifname "tailscale0" tcp dport ${toString containerPort} dnat to 10.100.0.2
        }

        chain postrouting {
          type nat hook postrouting priority srcnat;
          # Masquerade Tailscale -> container traffic to 10.100.0.1 (br-media) so
          # servarr sees RFC1918 LAN source traffic (allowed by Mullvad's LAN rule
          # and routed back via eth0 instead of wg0-mullvad).
          iifname "tailscale0" oifname "br-media" tcp dport ${toString containerPort} masquerade
        }
      '';
    };
  };
}
