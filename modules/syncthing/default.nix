{
  config,
  pkgs,
  lib,
  ...
}:
let
  hostname = config.networking.hostName;
  user = config.my.user.name;
  dataDir = config.my.storage.dataDir;
  userDataDir = "${dataDir}/${user}";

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
    package = pkgs.syncthing;
    user = user;
    overrideDevices = true;
    overrideFolders = true;
    dataDir = "${dataDir}/syncthing";
    guiAddress = "0.0.0.0:8384";
    guiPasswordFile = config.sops.secrets."syncthing/password".path;
    settings = {
      gui.user = user;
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
          path = "${userDataDir}/Pictures/Wallpapers";
          devices = allOtherDevices;
        };
        "Camera" = {
          path = "${userDataDir}/Pictures/Camera";
          devices = allOtherDevices;
        };
        "Screenshots" = {
          path = "${userDataDir}/Pictures/Screenshots";
          devices = allOtherDevices;
        };
        "Videos" = {
          path = "${userDataDir}/Videos";
          devices = lib.filter (d: d != coruscant) allOtherDevices;
        };
        "Documents" = {
          path = "${userDataDir}/Documents";
          devices = allOtherDevices;
          versioning = {
            type = "simple";
            params.keep = "5";
          };
        };
        "Downloads" = {
          path = "${userDataDir}/Downloads";
          devices = allOtherDevices;
        };
      };
    };
  };
}
