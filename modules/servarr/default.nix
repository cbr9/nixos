{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.my.services.servarr;
  servarrHealth = pkgs.writeShellApplication {
    name = "servarr-health";
    runtimeInputs = [
      pkgs.curl
      pkgs.systemd
    ];
    text = ''
      set -euo pipefail
      echo "== Container status =="
      systemctl is-active container@servarr.service

      echo "== Mullvad status (inside servarr) =="
      sudo nixos-container run servarr -- mullvad status

      echo "== Mullvad connectivity check (inside servarr) =="
      sudo nixos-container run servarr -- curl -fsS --max-time 10 https://am.i.mullvad.net/connected
      echo

      echo "== Local web UI ports =="
      for port in ${lib.concatStringsSep " " (map toString cfg.webPorts)}; do
        if [ "$port" = "8080" ]; then
          host="10.100.0.2"
        else
          host="127.0.0.1"
        fi
        if curl -sS --max-time 3 -o /dev/null "http://$host:$port/"; then
          echo "  ok   $host:$port"
        else
          echo "  FAIL $host:$port" >&2
          exit 1
        fi
      done
    '';
  };
in
{
  imports = [
    ./jellyfin.nix
    ./networking.nix
    ./container.nix
  ];

  options.my.services.servarr = {
    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.my.storage.dataDir}/media";
      description = "Base directory for media files and servarr service state.";
    };
    externalInterface = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Host external network interface used for NAT masquerading of the servarr container, or null to allow any outbound interface.";
    };
    mediaUser = lib.mkOption {
      type = lib.types.str;
      default = "media";
      description = "Shared media service user.";
    };
    mediaGroup = lib.mkOption {
      type = lib.types.str;
      default = "media";
      description = "Shared media service group.";
    };
    mediaUid = lib.mkOption {
      type = lib.types.int;
      default = 1100;
      description = "UID for the shared media user across host and container.";
    };
    mediaGid = lib.mkOption {
      type = lib.types.int;
      default = 1100;
      description = "GID for the shared media group across host and container.";
    };
    webPorts = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [
        5055 # Jellyseerr
        8080 # qBittorrent
        8096 # Jellyfin
        8989 # Sonarr
        7878 # Radarr
        9696 # Prowlarr
        6767 # Bazarr
        8686 # Lidarr
      ];
      description = "TCP ports exposed for servarr web interfaces over Tailscale and the container bridge.";
    };
  };

  config = {
    environment.systemPackages = [ servarrHealth ];

    # Decrypt secrets on the host; bind-mounted read-only into the container.
    sops.secrets."mullvad/account" = { };
    sops.secrets."qbittorrent/password-pbkdf2" = {
      owner = cfg.mediaUser;
      group = cfg.mediaGroup;
      mode = "0400";
    };

    # Create a matching media user/group on the host so bind-mounted
    # files have consistent ownership across the boundary.
    users.groups.${cfg.mediaGroup}.gid = cfg.mediaGid;
    users.users.${config.my.user.name}.extraGroups = [ cfg.mediaGroup ];
    users.users.${cfg.mediaUser} = {
      uid = cfg.mediaUid;
      group = cfg.mediaGroup;
      isSystemUser = true;
      extraGroups = [
        "video"
        "render"
      ];
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/jellyfin 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/jellyfin/cache 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/sonarr 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/radarr 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/bazarr 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/movies 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/tv 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/downloads 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/downloads/.incomplete 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/lidarr 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/music 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/prowlarr 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
      "d ${cfg.dataDir}/jellyseerr 0755 ${cfg.mediaUser} ${cfg.mediaGroup} -"
    ];

    services.sonarr = {
      enable = true;
      dataDir = "${cfg.dataDir}/sonarr";
      user = cfg.mediaUser;
      group = cfg.mediaGroup;
    };

    services.lidarr = {
      enable = true;
      dataDir = "${cfg.dataDir}/lidarr";
      user = cfg.mediaUser;
      group = cfg.mediaGroup;
    };

    services.radarr = {
      enable = true;
      dataDir = "${cfg.dataDir}/radarr";
      user = cfg.mediaUser;
      group = cfg.mediaGroup;
    };

    services.prowlarr = {
      enable = true;
      dataDir = "${cfg.dataDir}/prowlarr";
    };

    systemd.services.prowlarr.serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = lib.mkForce cfg.mediaUser;
      Group = lib.mkForce cfg.mediaGroup;
      ExecStart = lib.mkForce "${lib.getExe pkgs.prowlarr} -nobrowser -data=${config.services.prowlarr.dataDir}";
    };

    services.seerr = {
      enable = true;
      configDir = "${cfg.dataDir}/jellyseerr";
    };

    systemd.services.seerr.serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = lib.mkForce cfg.mediaUser;
      Group = lib.mkForce cfg.mediaGroup;
      ReadWritePaths = [ "${cfg.dataDir}/jellyseerr" ];
    };

    services.bazarr = {
      enable = true;
      user = cfg.mediaUser;
      group = cfg.mediaGroup;
      dataDir = "${cfg.dataDir}/bazarr";
    };
  };
}
