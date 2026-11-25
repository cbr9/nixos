{
  pkgs,
  lib,
  config,
  inputs,
  ...
}:
let
  openchamberBin = "${
    inputs.openchamber.packages.${pkgs.stdenv.hostPlatform.system}.openchamber
  }/bin/openchamber";
  # A supervisor loop that restarts the server when it exits, for hosts without
  # systemd. It starts itself in the background and does nothing when a
  # supervisor is already running.
  openchamberServer = pkgs.writeShellApplication {
    name = "openchamber-server";
    runtimeInputs = [ pkgs.coreutils ];
    # The sourced session vars are a store path shellcheck cannot follow.
    excludeShellChecks = [ "SC1091" ];
    text = ''
      state="$HOME/.local/state/openchamber-server"
      mkdir -p "$state"
      if [ "''${1-}" != "--supervise" ]; then
        if [ -f "$state/pid" ] && kill -0 "$(cat "$state/pid")" 2>/dev/null; then
          exit 0
        fi
        nohup "$0" --supervise >>"$state/log" 2>&1 </dev/null &
        exit 0
      fi
      echo $$ >"$state/pid"
      . ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh
      export PATH="${config.home.profileDirectory}/bin:/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
      OPENCHAMBER_UI_PASSWORD="$(cat ${config.sops.secrets."opencode/server-password".path})"
      if [ -z "$OPENCHAMBER_UI_PASSWORD" ]; then
        echo "openchamber-server: no UI password, refusing to bind 0.0.0.0" >&2
        exit 1
      fi
      export OPENCHAMBER_UI_PASSWORD
      while :; do
        ${openchamberBin} serve --foreground --host 0.0.0.0 --port 3100 || true
        sleep 5
      done
    '';
  };
in
{
  options.openchamber.server.enable = lib.mkEnableOption "an OpenChamber server on 0.0.0.0, supervised without systemd";

  config = lib.mkIf config.openchamber.server.enable {
    sops.secrets."opencode/server-password" = {
      sopsFile = ../../secrets/personal.yaml;
    };

    # Runs after sops-nix so the password file is decrypted before the start.
    # cron starts the supervisor at boot; the crontab keeps its other lines.
    home.activation.openchamber-server = lib.hm.dag.entryAfter [ "sops-nix" ] ''
      $DRY_RUN_CMD ${openchamberServer}/bin/openchamber-server
      if command -v crontab >/dev/null 2>&1; then
        $DRY_RUN_CMD sh -c '{ crontab -l 2>/dev/null | grep -v openchamber-server; echo "@reboot ${openchamberServer}/bin/openchamber-server"; } | crontab -'
      fi
    '';
  };
}
