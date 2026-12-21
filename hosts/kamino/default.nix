{
  config,
  lib,
  pkgs,
  ...
}:
let
  work = "${import ../../lib/work-src.nix}";
  ocServer = config.programs.openchamber.opencodeServer;
  opencodeUrl = "http://${ocServer.host}:${toString ocServer.port}";
  opencodePasswordPath = config.sops.secrets."opencode/server-password".path;
  opencodeServeEnsure = pkgs.writeShellApplication {
    name = "opencode-serve-ensure";
    runtimeInputs = [
      pkgs.procps
      pkgs.util-linux
    ];
    text = ''
      state_dir="${config.xdg.stateHome}/opencode"
      pid_file="$state_dir/serve.pid"
      log_file="$state_dir/serve.log"
      mkdir -p "$state_dir"

      if [ -f "$pid_file" ]; then
        pid="$(cat "$pid_file" 2>/dev/null || true)"
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
          exit 0
        fi
      fi

      if pgrep -u "$(id -u)" -f "opencode serve" >/dev/null 2>&1; then
        exit 0
      fi

      if [ -f "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh" ]; then
        # shellcheck disable=SC1091
        . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
      fi
      export PATH="${config.home.profileDirectory}/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
      if [ -r "${opencodePasswordPath}" ]; then
        OPENCODE_SERVER_PASSWORD="$(cat "${opencodePasswordPath}")"
        export OPENCODE_SERVER_PASSWORD
        export OPENCODE_PASSWORD="$OPENCODE_SERVER_PASSWORD"
      fi

      # shellcheck disable=SC2016
      setsid -f sh -c 'echo $$ > "$1"; shift; exec "$@"' _ "$pid_file" \
        "${config.programs.opencode.package}/bin/opencode" serve --hostname "${ocServer.host}" --port "${toString ocServer.port}" \
        >>"$log_file" 2>&1 </dev/null
    '';
  };
  openchamberPrefix = "${config.home.homeDirectory}/.openchamber/npm-global";
  openchamberWeb = pkgs.writeShellApplication {
    name = "openchamber";
    runtimeInputs = [ pkgs.nodejs_24 ];
    text = ''
      bin="${openchamberPrefix}/bin/openchamber"
      if [ ! -x "$bin" ]; then
        npm install -g @openchamber/web --prefix "${openchamberPrefix}" >&2
      fi
      if [ -f "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh" ]; then
        # shellcheck disable=SC1091
        . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
      fi
      export PATH="${config.home.profileDirectory}/bin:${openchamberPrefix}/bin:$PATH"
      ${opencodeServeEnsure}/bin/opencode-serve-ensure
      if [ -r "${opencodePasswordPath}" ]; then
        OPENCODE_SERVER_PASSWORD="$(cat "${opencodePasswordPath}")"
        export OPENCODE_SERVER_PASSWORD
        export OPENCODE_PASSWORD="$OPENCODE_SERVER_PASSWORD"
      fi
      export OPENCODE_HOST="${opencodeUrl}"
      export OPENCODE_SKIP_START="true"
      exec "$bin" "$@"
    '';
  };
in
{
  sops = {
    defaultSopsFile = "${work}/secrets/work.yaml";
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
    # Without systemd there is no $XDG_RUNTIME_DIR, so decrypt into the home directory.
    defaultSecretsMountPoint = "${config.home.homeDirectory}/.local/state/sops/secrets.d";
  };

  # kamino runs Linux without systemd, so sops-nix's default activation
  # (which delegates to systemctl) silently skips secret decryption. Override
  # it to run sops-install-secrets directly on every home-manager activation.
  home.activation.sops-nix = lib.mkForce (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      # sops-install-secrets requires XDG_RUNTIME_DIR to be set, even though no systemd creates it.
      export XDG_RUNTIME_DIR="${config.home.homeDirectory}/.local/state/sops"
      ${builtins.head config.systemd.user.services.sops-nix.Service.ExecStart}
    ''
  );

  home.packages = [
    opencodeServeEnsure
    openchamberWeb
    pkgs.nodejs_24
  ];

  programs.openchamber = {
    enable = true;
    headless = true;
    # kamino has no systemd; opencode-serve-ensure manages the daemon instead.
    opencodeServer.manageService = false;
  };

  programs.fish.loginShellInit = ''
    ${opencodeServeEnsure}/bin/opencode-serve-ensure
  '';

  imports = [
    (import "${work}/profiles/work/hm.nix")
  ];
}
