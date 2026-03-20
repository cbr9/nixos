{ mediaUser, mediaGroup }:
{
  services.jellyfin = {
    enable = true;
    dataDir = "/data/media/jellyfin";
    cacheDir = "/data/media/jellyfin/cache";
    user = mediaUser;
    group = mediaGroup;
  };
}
