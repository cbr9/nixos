{ pkgs, lib, ... }:
let
  # HDMI audio of the GPU, where the monitor's speakers are attached.
  monitorSink = "alsa_output.pci-0000_2d_00.1";

  suspendInhibit = pkgs.writeShellApplication {
    name = "media-suspend-inhibit";
    runtimeInputs = [
      pkgs.playerctl
      pkgs.systemd
      pkgs.coreutils
      pkgs.procps
      pkgs.gnugrep
    ];
    text = ''
      inhibit_pid=""

      stop_inhibit() {
        if [ -n "$inhibit_pid" ]; then
          pkill -P "$inhibit_pid" 2>/dev/null || true
          kill "$inhibit_pid" 2>/dev/null || true
          wait "$inhibit_pid" 2>/dev/null || true
          inhibit_pid=""
        fi
      }
      trap stop_inhibit EXIT

      while true; do
        if playerctl -a status 2>/dev/null | grep -qx Playing; then
          if [ -z "$inhibit_pid" ]; then
            systemd-inhibit --what=sleep --who=media-inhibit \
              --why="Media is playing" --mode=block sleep infinity &
            inhibit_pid=$!
          fi
        else
          stop_inhibit
        fi

        sleep 5
      done
    '';
  };
in
{
  home-manager.users.cabero = {
    xdg.configFile."wayland-pipewire-idle-inhibit/config.toml".source =
      (pkgs.formats.toml { }).generate "wayland-pipewire-idle-inhibit.toml"
        {
          media_minimum_duration = 5;
          idle_inhibitor = "wayland";
          sink_whitelist = [ { name = monitorSink; } ];
        };

    systemd.user.services.wayland-pipewire-idle-inhibit = {
      Unit = {
        Description = "Keep the screen awake while audio plays on the monitor";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = lib.getExe pkgs.wayland-pipewire-idle-inhibit;
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    systemd.user.services.media-suspend-inhibit = {
      Unit = {
        Description = "Keep the system awake while media is playing";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = lib.getExe suspendInhibit;
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
