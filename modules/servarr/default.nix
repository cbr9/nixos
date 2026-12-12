{
  config,
  pkgs,
  lib,
  ...
}:
let
  mediaUser = "media";
  mediaGroup = "media";
  mediaUid = 1100;
  mediaGid = 1100;
  webPorts = [
    5055 # Jellyseerr
    8080 # qBittorrent
    8096 # Jellyfin
    8989 # Sonarr
    7878 # Radarr
    9696 # Prowlarr
    6767 # Bazarr
    8686 # Lidarr
  ];
in
{
  imports = [
    (import ./jellyfin.nix {
      inherit
        config
        lib
        pkgs
        mediaUser
        mediaGroup
        ;
    })
    (import ./networking.nix { inherit pkgs webPorts; })
    (import ./container.nix {
      inherit
        config
        pkgs
        mediaUser
        mediaGroup
        mediaUid
        mediaGid
        webPorts
        ;
    })
  ];

  # Decrypt the Mullvad account token on the host; bind-mounted into the container.
  sops.secrets."mullvad/account" = { };

  # Create a matching media user/group on the host so bind-mounted
  # files have consistent ownership across the boundary.
  users.groups.${mediaGroup}.gid = mediaGid;
  users.users.${config.my.user.name}.extraGroups = [ mediaGroup ];
  users.users.${mediaUser} = {
    uid = mediaUid;
    group = mediaGroup;
    isSystemUser = true;
    extraGroups = [
      "video"
      "render"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /data/media 0755 ${mediaUser} ${mediaGroup} -"
    "d /data/media/jellyfin 0755 ${mediaUser} ${mediaGroup} -"
    "d /data/media/jellyfin/cache 0755 ${mediaUser} ${mediaGroup} -"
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
  ];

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

  systemd.services.prowlarr.serviceConfig = {
    DynamicUser = lib.mkForce false;
    User = lib.mkForce mediaUser;
    Group = lib.mkForce mediaGroup;
    ExecStart = lib.mkForce "${lib.getExe pkgs.prowlarr} -nobrowser -data=${config.services.prowlarr.dataDir}";
  };

  services.seerr = {
    enable = true;
    configDir = "/data/media/jellyseerr";
  };

  systemd.services.seerr.serviceConfig = {
    DynamicUser = lib.mkForce false;
    User = lib.mkForce mediaUser;
    Group = lib.mkForce mediaGroup;
    ReadWritePaths = [ "/data/media/jellyseerr" ];
  };

  services.bazarr = {
    enable = true;
    user = mediaUser;
    group = mediaGroup;
    dataDir = "/data/media/bazarr";
  };
}
