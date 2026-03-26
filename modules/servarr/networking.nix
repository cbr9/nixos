{ pkgs, webPorts }:
let
  webPortsList = builtins.concatStringsSep ", " (map toString webPorts);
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
  networking.firewall.interfaces.br-media.allowedTCPPorts = webPorts;
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = webPorts ++ [ 8096 ];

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
    externalInterface = "wlp4s0";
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
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [ pkgs.iproute2 ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      until ip link show tailscale0 >/dev/null 2>&1; do sleep 1; done
      ip route add 100.64.0.0/10 dev tailscale0 2>/dev/null || true
    '';
  };

  # Forward host ports to the container's web UIs via Tailscale only.
  networking.nftables = {
    enable = true;
    tables.media-forward = {
      family = "ip";
      content = ''
        chain prerouting {
          type nat hook prerouting priority dstnat;
          iifname "tailscale0" tcp dport { ${webPortsList} } dnat to 10.100.0.2
        }
      '';
    };
  };
}
