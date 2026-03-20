{
  config,
  pkgs,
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
    8989 # Sonarr
    7878 # Radarr
    9696 # Prowlarr
    6767 # Bazarr
    8686 # Lidarr
  ];
  qbittorrentPasswordKey = "qbittorrent/password";
  qbittorrentUsernameKey = "qbittorrent/username";
in
{
  imports = [
    (import ./jellyfin.nix { inherit mediaUser mediaGroup; })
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
        qbittorrentPasswordKey
        qbittorrentUsernameKey
        ;
    })
  ];

  # Decrypt the Mullvad account token on the host; bind-mounted into the container.
  sops.secrets."mullvad/account" = { };
  sops.secrets."qbittorrent/password" = {
    sopsFile = ../../../secrets/media-container.yaml;
    uid = mediaUid;
    gid = mediaGid;
  };
  sops.secrets."qbittorrent/username" = {
    sopsFile = ../../../secrets/media-container.yaml;
    uid = mediaUid;
    gid = mediaGid;
  };

  # Create a matching media user/group on the host so bind-mounted
  # files have consistent ownership across the boundary.
  users.groups.${mediaGroup}.gid = mediaGid;
  users.users.${mediaUser} = {
    uid = mediaUid;
    group = mediaGroup;
    isSystemUser = true;
    extraGroups = [
      "video"
      "render"
    ];
  };

  # Ensure the bind-mount targets exist on the host.
  systemd.tmpfiles.rules = [
    "d /data/media 0755 ${mediaUser} ${mediaGroup} -"
    "d /data/media/jellyfin 0755 ${mediaUser} ${mediaGroup} -"
    "d /data/media/jellyfin/cache 0755 ${mediaUser} ${mediaGroup} -"
  ];
}
