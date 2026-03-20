{ config, pkgs, ... }:
{
  # systemd-resolved acts as the mediator to route .ts.net queries to Tailscale
  # while sending standard internet traffic through Mullvad.
  services.resolved.enable = true;
  services.mullvad-vpn.enable = true;
  environment.systemPackages = [ pkgs.mullvad-vpn ];

  # When using two VPN interfaces, packets may arrive on tailscale0 but attempt
  # to leave via wg0-mullvad. 'loose' RPF prevents the kernel from dropping
  # these "asymmetric" packets, which is essential for VPN coexistence.
  networking.firewall.checkReversePath = "loose";

  # This avoids the "PID-chasing" of standard split-tunneling by excluding
  # the entire Tailscale network range at the firewall level.
  networking.nftables = {
    enable = true;
    tables.mullvad-bypass = {
      enable = config.services.mullvad-vpn.enable && config.services.tailscale.enable;
      family = "inet";
      content = ''
        chain excludeTailscale {
          # Use the 'route' hook to intercept packets before they are encapsulated
          type route hook output priority 0;
          policy accept;

          # 100.64.0.0/10 is the Shared Address Space (CGNAT) reserved for Tailscale.
          # This matches all Tailscale nodes and the internal DNS (100.100.100.100).
          # 0x00000f41: Tells Mullvad's connection tracker to ignore this flow.
          # 0x6d6f6c65: (Hex for 'mole') The routing mark that forces traffic 
          # to bypass the Mullvad tunnel and use the physical gateway.
          ip daddr 100.64.0.0/10 ct mark set 0x00000f41 meta mark set 0x6d6f6c65;
        }
      '';
    };
  };
}
