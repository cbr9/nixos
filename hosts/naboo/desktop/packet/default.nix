{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Packet (Quick Share client) uses mDNS (UDP 5353, already opened by
  # services.avahi.openFirewall in printing.nix) and TCP 9300 when
  # enable-static-port is true.
  networking.firewall.allowedTCPPorts = [ 9300 ];

  home-manager.users.${config.my.user.name} = {
    home.packages = [
      pkgs.packet
    ];

    dconf.settings."io/github/nozwock/Packet" = {
      enable-static-port = true;
    };

    # XDG Background/Autostart portal requests fail for non-sandboxed apps under
    # niri, so run `packet --background` directly as a graphical user service.
    systemd.user.services.packet = {
      Unit = {
        Description = "Packet Quick Share client";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${lib.getExe pkgs.packet} --background";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
