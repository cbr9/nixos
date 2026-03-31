{
  config,
  mediaUser,
  mediaGroup,
  mediaUid,
  mediaGid,
  webPorts,
  qbittorrentPasswordKey,
  qbittorrentUsernameKey,
  ...
}:
{
  containers.servarr = {
    autoStart = true;
    privateNetwork = true;
    hostBridge = "br-media";
    enableTun = true;

    # Bind-mount data and secrets.
    bindMounts = {
      "/data/media" = {
        hostPath = "/data/media";
        isReadOnly = false;
      };
      "/run/secrets/mullvad/account" = {
        hostPath = config.sops.secrets."mullvad/account".path;
        isReadOnly = true;
      };
      "/run/secrets/qbittorrent/password" = {
        hostPath = config.sops.secrets.${qbittorrentPasswordKey}.path;
        isReadOnly = true;
      };
      "/run/secrets/qbittorrent/username" = {
        hostPath = config.sops.secrets.${qbittorrentUsernameKey}.path;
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

        system.stateVersion = "25.11";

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
            allowedTCPPorts = webPorts;
          };
        };

        # ── Mullvad VPN ────────────────────────────────────────────────
        services.mullvad-vpn.enable = true;
        environment.systemPackages = [ pkgs.mullvad-vpn ];
        services.resolved.enable = true;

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
              pkgs.mullvad-vpn
              pkgs.coreutils
              pkgs.gnugrep
              pkgs.gawk
            ];
            rotateScript = ''
              current_entry=$(mullvad relay get | grep "Multihop entry:" | awk '{print $NF}')
              current_exit=$(mullvad relay get | grep "Location:" | awk '{print $NF}')

              entry=$(echo ${lib.concatStringsSep " " countries} | tr ' ' '\n' | grep -v "$current_entry" | shuf -n1)
              exit=$(echo ${lib.concatStringsSep " " countries} | tr ' ' '\n' | grep -v -e "$entry" -e "$current_exit" | shuf -n1)

              mullvad relay set tunnel wireguard entry location "$entry"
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
                # Wait for the mullvad daemon socket to be ready.
                for i in $(seq 1 30); do
                  mullvad status >/dev/null 2>&1 && break
                  sleep 1
                done

                # Log in only if no account is configured yet.
                if mullvad account get 2>&1 | grep -q "Not logged in"; then
                  mullvad account login "$(cat /run/secrets/mullvad/account)"
                fi

                mullvad relay set tunnel-protocol wireguard
                mullvad relay set tunnel wireguard --use-multihop on
                mullvad lan set allow
                mullvad auto-connect set on
                mullvad lockdown-mode set on
                mullvad tunnel set wireguard --daita on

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

            # ── Ensure all media services start after VPN is up ─────────
            sonarr.after = [ "mullvad-setup.service" ];
            sonarr.wants = [ "mullvad-setup.service" ];
            radarr.after = [ "mullvad-setup.service" ];
            radarr.wants = [ "mullvad-setup.service" ];
            prowlarr.after = [ "mullvad-setup.service" ];
            prowlarr.wants = [ "mullvad-setup.service" ];
            jellyseerr.after = [ "mullvad-setup.service" ];
            jellyseerr.wants = [ "mullvad-setup.service" ];
            qbittorrent.after = [ "mullvad-setup.service" ];
            qbittorrent.wants = [ "mullvad-setup.service" ];
            qbittorrent.preStart = lib.mkAfter ''
              conf="/data/media/qbittorrent/qBittorrent/config/qBittorrent.conf"
              hash=$(cat /run/secrets/${qbittorrentPasswordKey})
              user=$(cat /run/secrets/${qbittorrentUsernameKey})
              if [ -f "$conf" ]; then
                ${pkgs.gnused}/bin/sed -i "s|^WebUI\\\\Username=.*|WebUI\\\\Username=$user|" "$conf"
                if ${pkgs.gnugrep}/bin/grep -q "^WebUI\\\\Password_PBKDF2=" "$conf"; then
                  ${pkgs.gnused}/bin/sed -i "s|^WebUI\\\\Password_PBKDF2=.*|WebUI\\\\Password_PBKDF2=$hash|" "$conf"
                else
                  ${pkgs.gnused}/bin/sed -i "/^WebUI\\\\Username=/a WebUI\\\\Password_PBKDF2=$hash" "$conf"
                fi
              fi
            '';
            bazarr.after = [ "mullvad-setup.service" ];
            bazarr.wants = [ "mullvad-setup.service" ];
            lidarr.after = [ "mullvad-setup.service" ];
            lidarr.wants = [ "mullvad-setup.service" ];

            prowlarr.serviceConfig = {
              DynamicUser = lib.mkForce false;
              User = lib.mkForce mediaUser;
              Group = lib.mkForce mediaGroup;
              ExecStart = lib.mkForce "${lib.getExe pkgs.prowlarr} -nobrowser -data=${config.services.prowlarr.dataDir}";
            };
            jellyseerr.serviceConfig = {
              DynamicUser = lib.mkForce false;
              User = lib.mkForce mediaUser;
              Group = lib.mkForce mediaGroup;
              ReadWritePaths = [ "/data/media/jellyseerr" ];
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

        # ── Ensure data directories exist inside the container ─────────
        systemd.tmpfiles.rules = [
          "d /data/media 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/sonarr 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/radarr 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/bazarr 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/movies 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/tv 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/downloads 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/downloads/.incomplete 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/lidarr 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/music 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/prowlarr 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/jellyseerr 0755 ${mediaUser} ${mediaGroup} -"
          "d /data/media/qbittorrent 0755 ${mediaUser} ${mediaGroup} -"
        ];

        # ── Shared media user ──────────────────────────────────────────
        users.groups.${mediaGroup}.gid = mediaGid;
        users.users.${mediaUser} = {
          uid = mediaUid;
          group = mediaGroup;
          isSystemUser = true;
          home = "/var/lib/${mediaUser}";
          createHome = true;
        };

        # ── Media services ─────────────────────────────────────────────
        services.sonarr = {
          enable = true;
          dataDir = "/data/media/sonarr";
          user = mediaUser;
          group = mediaGroup;
        };

        services.lidarr = {
          enable = true;
          dataDir = "/data/media/lidarr";
          user = mediaUser;
          group = mediaGroup;
        };

        services.radarr = {
          enable = true;
          dataDir = "/data/media/radarr";
          user = mediaUser;
          group = mediaGroup;
        };

        services.prowlarr = {
          enable = true;
          dataDir = "/data/media/prowlarr";
        };

        services.jellyseerr = {
          enable = true;
          configDir = "/data/media/jellyseerr";
        };

        services.bazarr = {
          enable = true;
          user = mediaUser;
          group = mediaGroup;
          dataDir = "/data/media/bazarr";
        };

        services.qbittorrent = {
          enable = true;
          profileDir = "/data/media/qbittorrent";
          user = mediaUser;
          group = mediaGroup;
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
              Username = "placeholder";
            };
            Preferences.Downloads = {
              SavePath = "/data/media/downloads";
              TempPath = "/data/media/downloads/.incomplete";
              TempPathEnabled = true;
            };
          };
        };
      };
  };
}
