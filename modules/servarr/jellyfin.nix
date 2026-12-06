{
  config,
  lib,
  pkgs,
  mediaUser,
  mediaGroup,
}:
let
  apiKeyFile = config.sops.secrets."jellyfin/api-key".path;

  streamInhibit = pkgs.writeShellApplication {
    name = "jellyfin-stream-inhibit";
    runtimeInputs = [
      pkgs.curl
      pkgs.jq
      pkgs.systemd
      pkgs.coreutils
      pkgs.procps
    ];
    text = ''
      key=$(cat ${apiKeyFile})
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
        playing=$(curl -fsS -H "Authorization: MediaBrowser Token=$key" \
          http://127.0.0.1:8096/Sessions 2>/dev/null \
          | jq -r 'any(.[]; .NowPlayingItem != null)' 2>/dev/null || echo false)

        if [ "$playing" = true ] && [ -z "$inhibit_pid" ]; then
          systemd-inhibit --what=sleep --who=jellyfin \
            --why="Jellyfin is streaming media" --mode=block sleep infinity &
          inhibit_pid=$!
        elif [ "$playing" != true ]; then
          stop_inhibit
        fi

        sleep 30
      done
    '';
  };
in
{
  services.jellyfin = {
    enable = true;
    dataDir = "/data/media/jellyfin";
    cacheDir = "/data/media/jellyfin/cache";
    user = mediaUser;
    group = mediaGroup;
  };

  sops.secrets."jellyfin/api-key" = { };

  systemd.services.jellyfin-stream-inhibit = {
    description = "Keep the system awake while Jellyfin is streaming";
    wantedBy = [ "multi-user.target" ];
    after = [ "jellyfin.service" ];
    wants = [ "jellyfin.service" ];
    serviceConfig = {
      ExecStart = lib.getExe streamInhibit;
      Restart = "on-failure";
    };
  };
}
