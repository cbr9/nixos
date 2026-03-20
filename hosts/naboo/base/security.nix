{
  pkgs,
  ...
}:
{
  config = {
    security = {
      rtkit.enable = true;
      sudo = {
        enable = true;
        execWheelOnly = true;
      };
      polkit.enable = true;
    };

    services.gnome.gnome-keyring.enable = true;
    programs.seahorse.enable = true;

    networking.firewall.enable = true;
    networking.firewall.allowPing = true;

    services.openssh = {
      enable = false;
      settings = {
        PasswordAuthentication = false;
        PermitRootLogin = "no";
        KbdInteractiveAuthentication = false;
      };
    };

    security.auditd.enable = true;
    security.audit = {
      enable = true;
      # Log all commands executed as root
      rules = [
        "-a exit,always -F arch=b64 -S execve -F euid=0"
      ];
    };

    systemd = {
      user.services = {
        polkit-gnome-authentication-agent-1 = {
          description = "polkit-gnome-authentication-agent-1";
          wantedBy = [ "graphical-session.target" ];
          wants = [ "graphical-session.target" ];
          after = [ "graphical-session.target" ];
          serviceConfig = {
            Type = "simple";
            ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
            Restart = "on-failure";
            RestartSec = 1;
            TimeoutStopSec = 10;
          };
        };
      };
    };
  };
}
