{
  config,
  pkgs,
  lib,
  ...
}:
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
      noctalia=/run/current-system/sw/bin/noctalia
      sleep_pid=""

      stop_inhibit() {
        local pid="$1"
        if [ -n "$pid" ]; then
          pkill -P "$pid" 2>/dev/null || true
          kill "$pid" 2>/dev/null || true
          wait "$pid" 2>/dev/null || true
        fi
      }

      set_screen_off() {
        local want="$1" current
        if ! current=$("$noctalia" msg config-get idle.behavior.screen-off.enabled 2>/dev/null); then
          echo "media-inhibit: cannot read the screen-off setting" >&2
          return
        fi
        if [ "$current" = "$want" ]; then
          return
        fi
        if "$noctalia" msg config-set idle.behavior.screen-off.enabled "$want" >/dev/null 2>&1; then
          echo "media-inhibit: screen-off enabled=$want" >&2
        else
          echo "media-inhibit: failed to set screen-off enabled=$want" >&2
        fi
      }

      restore() {
        stop_inhibit "$sleep_pid"
        set_screen_off true
      }

      trap restore EXIT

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
          set_screen_off false
        else
          set_screen_off true
        fi

        sleep 5
      done
    '';
  };
in
{
  home-manager.users.${config.my.user.name}.systemd.user.services.media-inhibit = {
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
