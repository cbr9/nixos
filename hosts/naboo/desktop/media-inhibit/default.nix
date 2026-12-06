{ pkgs, lib, ... }:
let
  # HDMI audio of the GPU, where the monitor's speakers are attached.
  monitorSink = "alsa_output.pci-0000_2d_00.1";

  mediaInhibit = pkgs.writeShellApplication {
    name = "media-inhibit";
    runtimeInputs = [
      pkgs.playerctl
      pkgs.pulseaudio
      pkgs.jq
      pkgs.systemd
      pkgs.coreutils
      pkgs.procps
      pkgs.gnugrep
    ];
    text = ''
      sleep_pid=""
      screen_off_disabled=""

      stop_inhibit() {
        local pid="$1"
        if [ -n "$pid" ]; then
          pkill -P "$pid" 2>/dev/null || true
          kill "$pid" 2>/dev/null || true
          wait "$pid" 2>/dev/null || true
        fi
      }

      set_screen_off() {
        /run/current-system/sw/bin/noctalia msg config-set idle.behavior.screen-off.enabled "$1" >/dev/null 2>&1 || true
      }

      restore() {
        stop_inhibit "$sleep_pid"
        set_screen_off true
      }

      trap restore EXIT
      set_screen_off true

      media_playing() {
        playerctl -a status 2>/dev/null | grep -qx Playing
      }

      monitor_playing() {
        local index
        index=$(pactl -f json list sinks | jq -r --arg p "${monitorSink}" \
          '.[] | select(.name | startswith($p)) | .index' | head -n1)
        [ -n "$index" ] || return 1
        pactl -f json list sink-inputs \
          | jq -e --argjson s "$index" 'any(.[]; .sink == $s and .corked == false)' >/dev/null
      }

      while true; do
        if media_playing; then
          if [ -z "$sleep_pid" ]; then
            systemd-inhibit --what=sleep --who=media-inhibit \
              --why="Media is playing" --mode=block sleep infinity &
            sleep_pid=$!
          fi
        else
          stop_inhibit "$sleep_pid"
          sleep_pid=""
        fi

        if monitor_playing; then
          if [ -z "$screen_off_disabled" ]; then
            set_screen_off false
            screen_off_disabled=1
          fi
        else
          if [ -n "$screen_off_disabled" ]; then
            set_screen_off true
            screen_off_disabled=""
          fi
        fi

        sleep 5
      done
    '';
  };
in
{
  home-manager.users.cabero.systemd.user.services.media-inhibit = {
    Unit = {
      Description = "Keep the system awake while media is playing, and the screen on while monitor audio plays";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = lib.getExe mediaInhibit;
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
