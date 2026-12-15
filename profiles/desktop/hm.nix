{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  antigravityPkgs = inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  imports = [
    ../../modules/user/home-gui.nix
    ../../modules/ghostty/hm.nix
    ../../modules/hex/hm.nix
    ../../modules/yubikey/hm.nix
  ];

  home.packages = with antigravityPkgs; [
    default
    google-antigravity-cli
  ];

  # Run the headless Antigravity Remote Control daemon at boot (no login needed
  # because linger = true is set in modules/user/default.nix).
  systemd.user.services.antigravity-cli-daemon = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit = {
      Description = "Antigravity remote-control daemon";
      After = [ "network.target" ];
      StartLimitIntervalSec = 0;
    };
    Service = {
      Type = "simple";
      ExecStart = "${antigravityPkgs.google-antigravity-cli}/bin/agy remote-control serve";
      Restart = "on-failure";
      RestartSec = "10s";
      RestartPreventExitStatus = 3;
      TimeoutStopSec = "30s";
    };
    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
