{
  self,
  pkgs,
  lib,
}:
let
  nabooCfg = self.nixosConfigurations.naboo.config;
  egressKillswitch = nabooCfg.containers.servarr.config.networking.nftables.tables.egress-killswitch;
in
pkgs.testers.runNixOSTest {
  name = "servarr-mullvad-networking";

  nodes = {
    # Simulates the LAN router + Mullvad WireGuard relay + an "internet" HTTP server
    # that echoes the client's source IP so we can prove traffic exits via wg0-mullvad.
    router =
      { pkgs, ... }:
      {
        virtualisation.vlans = [
          1
          2
          3
        ];

        networking = {
          useDHCP = false;
          firewall.enable = false;
          interfaces.eth1.ipv4.addresses = lib.mkForce [
            {
              address = "10.201.0.1";
              prefixLength = 24;
            }
          ];
          interfaces.eth2.ipv4.addresses = lib.mkForce [
            {
              address = "10.202.0.1";
              prefixLength = 24;
            }
          ];
          # Simulates a remote Tailscale peer on CGNAT (100.64.0.0/10)
          interfaces.eth3.ipv4.addresses = lib.mkForce [
            {
              address = "100.64.0.10";
              prefixLength = 24;
            }
          ];
          interfaces.lo.ipv4.addresses = [
            {
              address = "198.51.100.10"; # Mock Mullvad relay endpoint
              prefixLength = 32;
            }
            {
              address = "203.0.113.10"; # Mock internet HTTP server
              prefixLength = 32;
            }
          ];
        };

        boot.kernel.sysctl."net.ipv4.ip_forward" = 1;
        environment.systemPackages = with pkgs; [
          curl
          wireguard-tools
          iproute2
        ];

        systemd.services.mock-internet-http = {
          description = "Echo client source IP over HTTP";
          wantedBy = [ "multi-user.target" ];
          after = [ "network.target" ];
          script = ''
            exec ${pkgs.python3}/bin/python3 - <<'PY'
            from http.server import BaseHTTPRequestHandler, HTTPServer
            class H(BaseHTTPRequestHandler):
                def do_GET(self):
                    body = self.client_address[0].encode()
                    self.send_response(200)
                    self.send_header("Content-Length", str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
                def log_message(self, *args):
                    pass
            HTTPServer(("0.0.0.0", 80), H).serve_forever()
            PY
          '';
        };
      };

    # Host running the real modules/servarr/networking.nix + servarr container
    # with two uplinks (eth1 = Ethernet metric 100, eth2 = Wi-Fi metric 600).
    host =
      { pkgs, ... }:
      {
        imports = [
          ../modules/servarr/networking.nix
        ];

        # Provide the options expected by modules/servarr/networking.nix, matching naboo.
        options.my.services.servarr = {
          externalInterface = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = nabooCfg.my.services.servarr.externalInterface;
          };
          webPorts = lib.mkOption {
            type = lib.types.listOf lib.types.port;
            default = nabooCfg.my.services.servarr.webPorts;
          };
        };

        config = {
          virtualisation.vlans = [
            1
            2
            3
          ];

          networking = {
            useDHCP = false;
            interfaces.eth1 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "10.201.0.2";
                  prefixLength = 24;
                }
              ];
              ipv4.routes = [
                {
                  address = "0.0.0.0";
                  prefixLength = 0;
                  via = "10.201.0.1";
                  options.metric = "100";
                }
              ];
            };
            interfaces.eth2 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "10.202.0.2";
                  prefixLength = 24;
                }
              ];
              ipv4.routes = [
                {
                  address = "0.0.0.0";
                  prefixLength = 0;
                  via = "10.202.0.1";
                  options.metric = "600";
                }
              ];
            };
            interfaces.eth3.ipv4.addresses = lib.mkForce [ ];
          };

          # Prevent media-tailscale-route from waiting on tailscale0 in the VM.
          systemd.services.media-tailscale-route.enable = lib.mkForce false;

          environment.systemPackages = with pkgs; [
            curl
            iproute2
            nftables
          ];

          containers.servarr = {
            autoStart = true;
            privateNetwork = true;
            hostBridge = "br-media";
            enableTun = true;

            config =
              { pkgs, ... }:
              {
                system.stateVersion = "26.05";
                networking = {
                  useHostResolvConf = false;
                  interfaces.eth0.ipv4.addresses = [
                    {
                      address = "10.100.0.2";
                      prefixLength = 24;
                    }
                  ];
                  defaultGateway = "10.100.0.1";
                  firewall = {
                    enable = true;
                    trustedInterfaces = [ "wg0-mullvad" ];
                    allowedTCPPorts = [ 8080 ];
                  };
                  # Use the exact egress-killswitch nftables table from naboo's servarr container.
                  nftables = {
                    enable = true;
                    tables.egress-killswitch = egressKillswitch;
                  };
                };

                environment.systemPackages = with pkgs; [
                  curl
                  iproute2
                  wireguard-tools
                ];

                # Mock qBittorrent WebUI on port 8080 to verify inbound replies work with kill switch active.
                systemd.services.mock-webui = {
                  description = "Mock qBittorrent WebUI";
                  wantedBy = [ "multi-user.target" ];
                  after = [ "network.target" ];
                  script = ''
                    exec ${pkgs.python3}/bin/python3 - <<'PY'
                    from http.server import BaseHTTPRequestHandler, HTTPServer
                    class H(BaseHTTPRequestHandler):
                        def do_GET(self):
                            body = b"webui-ok"
                            self.send_response(200)
                            self.send_header("Content-Length", str(len(body)))
                            self.end_headers()
                            self.wfile.write(body)
                        def log_message(self, *args):
                            pass
                    HTTPServer(("0.0.0.0", 8080), H).serve_forever()
                    PY
                  '';
                };
              };
          };
        };
      };
  };

  testScript = ''
    start_all()
    router.wait_for_unit("mock-internet-http.service")
    host.wait_for_unit("container@servarr.service")
    host.wait_until_succeeds("nixos-container run servarr -- systemctl is-active mock-webui.service")
    host.wait_until_succeeds("nixos-container run servarr -- systemctl is-active nftables.service")

    # Sanity check: host itself can reach the mock internet HTTP server directly.
    host_ip = host.succeed("curl -sS --max-time 5 http://203.0.113.10/").strip()
    assert host_ip == "10.201.0.2", f"expected host to reach internet via eth1 (10.201.0.2), got {host_ip!r}"

    # 1. Kill switch test: with wg0-mullvad down, unmarked egress from servarr MUST be blocked.
    host.fail("nixos-container run servarr -- curl -sS --max-time 2 http://203.0.113.10/")

    # 2. Inbound WebUI replies (port 8080) MUST still work while the egress kill switch is active.
    webui = host.succeed("curl -sS --max-time 5 http://10.100.0.2:8080/").strip()
    assert webui == "webui-ok", f"expected webui-ok, got {webui!r}"

    # 2b. Tailscale DNAT (tailscale0:8080 -> 10.100.0.2:8080) and exit-node bypass (table 52 vs priority 5200).
    host.succeed("""
      ip link set eth3 down
      ip link set eth3 name tailscale0
      ip addr add 100.64.0.2/24 dev tailscale0
      ip link set tailscale0 up
      ip route replace 100.64.0.0/10 dev tailscale0
      # Simulate an active Tailscale exit node sending default traffic to table 52 (priority 5270)
      # while preserving local subnet reachability via throw routes (as tailscaled does).
      ip route replace throw 10.100.0.0/24 table 52
      ip route replace throw 100.64.0.0/24 table 52
      ip route replace default via 100.64.0.10 dev tailscale0 table 52
      ip rule add lookup 52 priority 5270
    """)
    ts_webui = router.succeed("curl -sS --max-time 5 http://100.64.0.2:8080/").strip()
    assert ts_webui == "webui-ok", f"expected Tailscale DNAT webui-ok, got {ts_webui!r}"

    # 3. Bring up a real WireGuard tunnel (wg0-mullvad) with Mullvad's mole fwmark (0x6d6f6c65).
    router_priv = router.succeed("wg genkey").strip()
    router_pub = router.succeed(f"echo '{router_priv}' | wg pubkey").strip()
    client_priv = host.succeed("nixos-container run servarr -- wg genkey").strip()
    client_pub = host.succeed(f"nixos-container run servarr -- sh -c \"echo '{client_priv}' | wg pubkey\"").strip()

    router.succeed(f"""
      ip link add wg-relay type wireguard
      ip addr add 10.64.0.1/24 dev wg-relay
      printf '%s' '{router_priv}' > /tmp/wg-relay.key
      wg set wg-relay private-key /tmp/wg-relay.key listen-port 51820 peer '{client_pub}' allowed-ips 10.64.0.2/32
      ip link set wg-relay up
    """)

    host.succeed(f"""
      nixos-container run servarr -- sh -c "
        set -e
        ip link add wg0-mullvad type wireguard
        ip addr add 10.64.0.2/24 dev wg0-mullvad
        printf '%s' '{client_priv}' > /tmp/wg-client.key
        wg set wg0-mullvad private-key /tmp/wg-client.key fwmark 0x6d6f6c65 peer '{router_pub}' endpoint 198.51.100.10:51820 allowed-ips 0.0.0.0/0
        ip link set wg0-mullvad up
        # Mirror Mullvad's allow-LAN routing: RFC1918 local bridge throws to main,
        # everything else (including Tailscale CGNAT 100.64.0.0/10) routes via wg0-mullvad.
        ip route add throw 10.100.0.0/24 table 51820
        ip route add default dev wg0-mullvad table 51820
        ip rule add not fwmark 0x6d6f6c65 lookup 51820 priority 100
      "
    """)

    # 4. Container reaches internet ONLY through wg0-mullvad (source IP is tunnel IP 10.64.0.2).
    via_eth = host.succeed("nixos-container run servarr -- curl -sS --max-time 5 http://203.0.113.10/").strip()
    assert via_eth == "10.64.0.2", f"expected traffic via wg0-mullvad (10.64.0.2) over eth1, got {via_eth!r}"

    # 4b. Remote Tailscale WebUI access (:8080) MUST still work while wg0-mullvad is active
    # (requires host postrouting masquerade so servarr sees RFC1918 10.100.0.1, not 100.64.0.10).
    ts_webui_vpn = router.succeed("curl -sS --max-time 5 http://100.64.0.2:8080/").strip()
    assert ts_webui_vpn == "webui-ok", f"expected Tailscale DNAT webui-ok with VPN up, got {ts_webui_vpn!r}"

    # 5. Failover test: bring down primary uplink (eth1) so host falls back to secondary uplink (eth2).
    host.succeed("ip link set eth1 down")
    via_wifi = host.succeed("nixos-container run servarr -- curl -sS --max-time 5 http://203.0.113.10/").strip()
    assert via_wifi == "10.64.0.2", f"expected traffic via wg0-mullvad (10.64.0.2) over eth2 fallback, got {via_wifi!r}"

    # 6. Drop wg0-mullvad and confirm kill switch immediately blocks egress again (no leak).
    host.succeed("""
      nixos-container run servarr -- sh -c "
        ip rule del not fwmark 0x6d6f6c65 lookup 51820 priority 100
        ip link del wg0-mullvad
      "
    """)
    host.fail("nixos-container run servarr -- curl -sS --max-time 2 http://203.0.113.10/")
  '';
}
