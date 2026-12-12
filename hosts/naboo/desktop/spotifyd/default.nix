{
  config,
  pkgs,
  lib,
  ...
}:
let
  zeroconfPort = 57000;

  # Runs as the user so it plays through the user's PipeWire session and
  # exposes MPRIS on the session bus, which media-inhibit reads.
  spotifydConfig = (pkgs.formats.toml { }).generate "spotifyd.conf" {
    global = {
      device_name = config.networking.hostName;
      device_type = "computer";
      backend = "alsa";
      device = "default";
      use_mpris = true;
      zeroconf_port = zeroconfPort;
    };
  };
in
{
  networking.firewall.allowedTCPPorts = [ zeroconfPort ];

  home-manager.users.${config.my.user.name}.systemd.user.services.spotifyd = {
    Unit = {
      Description = "Spotify Connect device";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${lib.getExe pkgs.spotifyd} --no-daemon --config-path ${spotifydConfig}";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
