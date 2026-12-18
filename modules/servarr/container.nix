{
  config,
  ...
}:
let
  cfg = config.my.services.servarr;
  primaryUser = config.my.user.name;
in
{
  containers.servarr = {
    autoStart = true;
    privateNetwork = true;
    hostBridge = "br-media";
    enableTun = true;

    bindMounts = {
      ${cfg.dataDir} = {
        hostPath = cfg.dataDir;
        isReadOnly = false;
      };
      "/run/secrets/mullvad/account" = {
        hostPath = config.sops.secrets."mullvad/account".path;
        isReadOnly = true;
      };
      "/run/secrets/qbittorrent/password-pbkdf2" = {
        hostPath = config.sops.secrets."qbittorrent/password-pbkdf2".path;
        isReadOnly = true;
      };

    };
    config =
      {
        pkgs,
        lib,
        config,
        ...
      }:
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
          nameservers = [ "194.242.2.2" ]; # Mullvad DNS
          firewall = {
            enable = true;
            trustedInterfaces = [ "wg0-mullvad" ];
            allowedTCPPorts = cfg.webPorts;
          };
        };

        # ── Mullvad VPN ────────────────────────────────────────────────
        services.mullvad-vpn.enable = true;
        services.resolved.enable = true;

        # Kill switch independent of the Mullvad daemon: outbound traffic may
        # only leave through the tunnel. The daemon's relay traffic carries
        # Mullvad's firewall mark 0x6d6f6c65 (the "mole" mark) and is the only
        # exemption. Replies to inbound connections are allowed.
        networking.nftables = {
          enable = true;
          tables.egress-killswitch = {
            family = "inet";
            content = ''
              chain output {
                type filter hook output priority 0; policy drop;
                oifname "lo" accept
                oifname "wg0-mullvad" accept
                meta mark 0x6d6f6c65 accept
                ct state established,related accept
              }
            '';
          };
        };

        nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "ookla-speedtest" ];
        environment.systemPackages = [ pkgs.ookla-speedtest ];

        # ── Mullvad setup & rotation ─────────────────────────────────
        systemd.services =
          let
            countries = [
              "se"
              "ch"
              "de"
              "nl"
              "no"
              "fi"
              "dk"
              "at"
              "ro"
              "es"
            ];
            mullvadPath = [
              config.services.mullvad-vpn.package
              pkgs.coreutils
              pkgs.gnugrep
              pkgs.gawk
            ];
            rotateScript = ''
              current_entry=$(mullvad relay get | grep "Entry location" | awk '{print $NF}')
              current_exit=$(mullvad relay get | grep "^Location" | awk '{print $NF}')

              entry=$(echo ${lib.concatStringsSep " " countries} | tr ' ' '\n' | grep -v "$current_entry" | shuf -n1)
              exit=$(echo ${lib.concatStringsSep " " countries} | tr ' ' '\n' | grep -v -e "$entry" -e "$current_exit" | shuf -n1)

              mullvad relay set entry location "$entry"
              mullvad relay set location "$exit"
              mullvad connect --wait
            '';
          in
          {
            mullvad-setup = {
              description = "Configure Mullvad VPN and kill switch";
              after = [ "mullvad-daemon.service" ];
              wants = [ "mullvad-daemon.service" ];
              wantedBy = [ "multi-user.target" ];
              path = mullvadPath;
              serviceConfig = {
                Type = "oneshot";
                RemainAfterExit = true;
              };
              script = ''
                # Turn lockdown back on however this run ends, so a failed
                # relay change cannot leave the kill switch off.
                trap 'mullvad lockdown-mode set on' EXIT

                # Wait for the mullvad daemon socket to be ready.
                for i in $(seq 1 30); do
                  mullvad status >/dev/null 2>&1 && break
                  sleep 1
                done

                # Log in only if no account is configured yet.
                if mullvad account get 2>&1 | grep -q "Not logged in"; then
                  mullvad account login "$(cat /run/secrets/mullvad/account)"
                fi

                mullvad relay set multihop on
                mullvad lan set allow
                mullvad auto-connect set on
                mullvad lockdown-mode set off
                ${rotateScript}
              '';
            };

            mullvad-rotate = {
              description = "Rotate Mullvad relay servers";
              after = [ "mullvad-setup.service" ];
              requires = [ "mullvad-setup.service" ];
              path = mullvadPath;
              serviceConfig.Type = "oneshot";
              script = rotateScript;
            };

            qbittorrent = {
              after = [ "mullvad-setup.service" ];
              wants = [ "mullvad-setup.service" ];
              serviceConfig.ExecStartPre = lib.mkAfter [
                (pkgs.writeShellScript "inject-qbittorrent-password" ''
                  set -euo pipefail
                  conf="${cfg.dataDir}/qbittorrent/qBittorrent/config/qBittorrent.conf"
                  secret="/run/secrets/qbittorrent/password-pbkdf2"
                  ${pkgs.python3}/bin/python3 - "$conf" "$secret" <<'PY'
                  import pathlib, sys
                  conf = pathlib.Path(sys.argv[1])
                  pw = pathlib.Path(sys.argv[2]).read_text().strip()
                  conf.write_text(conf.read_text().replace("__QBITTORRENT_PASSWORD_PBKDF2__", pw))
                  PY
                '')
              ];
            };
          };

        systemd.timers.mullvad-rotate = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "hourly";
            RandomizedDelaySec = "1h";
            Persistent = true;
          };
        };

        systemd.tmpfiles.rules = [
          "d ${cfg.dataDir} 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
          "d ${cfg.dataDir}/downloads 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
          "d ${cfg.dataDir}/downloads/.incomplete 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
          "d ${cfg.dataDir}/qbittorrent 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
        ];

        # ── Shared media user ──────────────────────────────────────────
        users.groups.${cfg.mediaGroup}.gid = cfg.mediaGid;
        users.users.${cfg.mediaUser} = {
          uid = cfg.mediaUid;
          group = cfg.mediaGroup;
          isSystemUser = true;
          home = "/var/lib/${cfg.mediaUser}";
          createHome = true;
        };

        services.qbittorrent = {
          enable = true;
          profileDir = "${cfg.dataDir}/qbittorrent";
          user = cfg.mediaUser;
          group = cfg.mediaGroup;
          serverConfig = {
            LegalNotice.Accepted = true;
            BitTorrent.Session = {
              DHTEnabled = true;
              AnonymousMode = true;
              MaxActiveDownloads = -1;
              MaxActiveTorrents = -1;
              MaxActiveUploads = -1;
              QueueingSystemEnabled = false;
            };
            Preferences.WebUI = {
              Username = primaryUser;
              Password_PBKDF2 = "__QBITTORRENT_PASSWORD_PBKDF2__";
            };
            Preferences.Downloads = {
              SavePath = "${cfg.dataDir}/downloads";
              TempPath = "${cfg.dataDir}/downloads/.incomplete";
              TempPathEnabled = true;
            };
          };
        };
      };
  };
}
