{ config, pkgs, ... }:

{
  services.immich = {
    enable = true;
    package = pkgs.master.immich;
    host = "0.0.0.0";
    port = 2283;
    openFirewall = true;
    mediaLocation = "${config.my.storage.dataDir}/immich";
  };
}
