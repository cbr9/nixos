{
  config,
  pkgs,
  lib,
  ...
}:
let
  hostname = config.networking.hostName;

  coruscant = "coruscant";
  naboo = "naboo";
  endor = "endor";

  allDevices = [
    coruscant
    naboo
    endor
  ];
  allOtherDevices = lib.filter (d: d != hostname) allDevices;
in
{
  sops.secrets."syncthing/password" = {
    owner = config.services.syncthing.user;
  };

  services.syncthing = {
    enable = true;
    package = pkgs.unstable.syncthing;
    user = "cabero";
    overrideDevices = true;
    overrideFolders = true;
    dataDir = "/data/syncthing";
    guiAddress = "0.0.0.0:8384";
    guiPasswordFile = config.sops.secrets."syncthing/password".path;
    settings = {
      gui.user = "cabero";
      devices = {
        ${coruscant} = {
          id = "FKZNKQ5-UGQST6F-5E4MUAW-PMTFTC6-QWYNZPM-KL4XMSV-OK3ZNVS-FMH44AN";
          addresses = [
            "tcp://${coruscant}.fin-gopher.ts.net:22000"
            "dynamic"
          ];
        };
        ${naboo} = {
          id = "DG5SQOM-7HM5R54-KVTXVMZ-FXFEPAW-EKXIMQB-UPE42SQ-WTXIRFS-37FABQ5";
          addresses = [
            "tcp://${naboo}.fin-gopher.ts.net:22000"
            "dynamic"
          ];
        };
        ${endor} = {
          id = "BBDIZFK-MENZTQX-IDNCLXE-A5EFTIK-CGHPEXH-JTS6YCY-3BLFLFV-YM2VRQK";
          addresses = [
            "tcp://${endor}.fin-gopher.ts.net:22000"
            "dynamic"
          ];
        };
      };

      folders = {
        "Wallpapers" = {
          path = "/data/cabero/Pictures/Wallpapers";
          devices = allOtherDevices;
        };
        "Camera" = {
          path = "/data/cabero/Pictures/Camera";
          devices = allOtherDevices;
        };
        "Screenshots" = {
          path = "/data/cabero/Pictures/Screenshots";
          devices = allOtherDevices;
        };
        "Videos" = {
          path = "/data/cabero/Videos";
          devices = lib.filter (d: d != coruscant) allOtherDevices;
        };
        "Documents" = {
          path = "/data/cabero/Documents";
          devices = allOtherDevices;
          versioning = {
            type = "simple";
            params.keep = "5";
          };
        };
        "Downloads" = {
          path = "/data/cabero/Downloads";
          devices = allOtherDevices;
        };
      };
    };
  };
}
