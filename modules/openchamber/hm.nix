{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.openchamber;
  serverCfg = cfg.opencodeServer;
  opencodeUrl = "http://${serverCfg.host}:${toString serverCfg.port}";
  passwordPath = config.sops.secrets."opencode/server-password".path;
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  # Wrap the Linux desktop app so OpenChamber always connects to the external
  # persistent OpenCode server whether launched from a terminal or .desktop
  # entry. On macOS the app bundle is signed (dontFixup = true), so these
  # variables are set via launchd.user.envVariables / launchctl setenv instead.
  openchamberPackage =
    if isLinux && serverCfg.enable then
      pkgs.symlinkJoin {
        name = "openchamber-${pkgs.openchamber.app.version}";
        paths = [ pkgs.openchamber.app ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          rm "$out/bin/openchamber"
          makeWrapper "${pkgs.openchamber.app}/bin/openchamber" "$out/bin/openchamber" \
            --set OPENCODE_HOST "${opencodeUrl}" \
            --set OPENCODE_SKIP_START "true" \
            --run 'if [ -r "${passwordPath}" ]; then OPENCODE_SERVER_PASSWORD="$(cat "${passwordPath}")"; export OPENCODE_SERVER_PASSWORD; export OPENCODE_PASSWORD="$OPENCODE_SERVER_PASSWORD"; fi'
          if [ -f "$out/share/applications/openchamber.desktop" ]; then
            rm "$out/share/applications/openchamber.desktop"
            substitute "${pkgs.openchamber.app}/share/applications/openchamber.desktop" \
              "$out/share/applications/openchamber.desktop" \
              --replace-fail "${pkgs.openchamber.app}/bin/openchamber" "$out/bin/openchamber"
          fi
        '';
        inherit (pkgs.openchamber.app) meta;
      }
    else
      pkgs.openchamber.app;

  servicePath =
    if isDarwin then
      "${config.home.homeDirectory}/.local/bin:${config.home.profileDirectory}/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    else
      "${config.home.homeDirectory}/.local/bin:${config.home.profileDirectory}/bin:/run/wrappers/bin:/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin";

  opencodeServeScript = pkgs.writeShellScript "opencode-serve" ''
    if [ -f "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh" ]; then
      . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
    fi
    export PATH="${servicePath}:$PATH"
    unset OPENCODE_HOST OPENCODE_SKIP_START
    if [ ! -r "${passwordPath}" ]; then
      echo "opencode-serve: waiting for readable secret at ${passwordPath}" >&2
      exit 1
    fi
    OPENCODE_SERVER_PASSWORD="$(cat "${passwordPath}")"
    export OPENCODE_SERVER_PASSWORD
    export OPENCODE_PASSWORD="$OPENCODE_SERVER_PASSWORD"
    ${lib.optionalString isDarwin ''
      /bin/launchctl setenv OPENCODE_SERVER_PASSWORD "$OPENCODE_SERVER_PASSWORD"
      /bin/launchctl setenv OPENCODE_PASSWORD "$OPENCODE_SERVER_PASSWORD"
    ''}
    exec "${config.programs.opencode.package}/bin/opencode" serve \
      --hostname "${serverCfg.host}" \
      --port "${toString serverCfg.port}"
  '';

  # Run OpenChamber's bundled Electron server service (dist-bundle/service.mjs)
  # headlessly via ELECTRON_RUN_AS_NODE=1 so private relay and local sessions
  # work without a desktop session. Matching buildId/registryId lets the desktop
  # GUI warm-attach to this same server whenever it is launched.
  openchamberExecPath = "${pkgs.openchamber.app}/lib/openchamber/openchamber";
  openchamberResourcesPath = "${pkgs.openchamber.app}/lib/openchamber/resources";
  openchamberEntryPath = "${openchamberResourcesPath}/app.asar/dist-bundle/service.mjs";
  openchamberUserDataDir = "${config.xdg.configHome}/OpenChamber";

  openchamberServiceScript = pkgs.writeShellScript "openchamber-service" ''
    if [ -f "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh" ]; then
      . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
    fi
    export PATH="${servicePath}:$PATH"
    ${lib.optionalString serverCfg.enable ''
      if [ ! -r "${passwordPath}" ]; then
        echo "openchamber-service: waiting for readable secret at ${passwordPath}" >&2
        exit 1
      fi
      OPENCODE_SERVER_PASSWORD="$(cat "${passwordPath}")"
      export OPENCODE_SERVER_PASSWORD
      export OPENCODE_PASSWORD="$OPENCODE_SERVER_PASSWORD"
      export OPENCODE_HOST="${opencodeUrl}"
      export OPENCODE_SKIP_START="true"
      for _ in $(${pkgs.coreutils}/bin/seq 1 30); do
        if ${pkgs.curl}/bin/curl -s --max-time 1 -o /dev/null "${opencodeUrl}/"; then
          break
        fi
        ${pkgs.coreutils}/bin/sleep 0.5
      done
    ''}

    IFS=$'\t' read -r build_id registry_id < <(
      ELECTRON_RUN_AS_NODE=1 "${openchamberExecPath}" -e '
        const crypto = require("node:crypto");
        const fs = require("node:fs");
        const path = require("node:path");
        const entry = process.argv[1];
        const version = process.argv[2];
        const execPath = process.argv[3];
        const userData = process.argv[4];
        const hash = crypto.createHash("sha256").update(fs.readFileSync(entry)).digest("hex").slice(0, 12);
        let serverSuffix = "";
        try {
          const parsed = JSON.parse(fs.readFileSync(path.join(path.dirname(entry), "server-build.json"), "utf8"));
          if (parsed && typeof parsed.server === "string" && parsed.server) serverSuffix = "+" + parsed.server;
        } catch {}
        const buildId = version + "+" + hash + serverSuffix;
        const registryId = crypto.createHash("sha256").update(JSON.stringify([execPath, userData])).digest("hex");
        process.stdout.write(buildId + "\t" + registryId + "\n");
      ' "${openchamberEntryPath}" "${pkgs.openchamber.app.version}" "${openchamberExecPath}" "${openchamberUserDataDir}"
    )

    export ELECTRON_RUN_AS_NODE=1
    export OPENCHAMBER_SERVICE_USER_DATA="${openchamberUserDataDir}"
    export OPENCHAMBER_SERVICE_SETTINGS_PATH="${config.xdg.configHome}/openchamber/settings.json"
    export OPENCHAMBER_SERVICE_APP_VERSION="${pkgs.openchamber.app.version}"
    export OPENCHAMBER_SERVICE_BUILD_ID="$build_id"
    export OPENCHAMBER_SERVICE_PACKAGED="1"
    export OPENCHAMBER_SERVICE_RESOURCES_PATH="${openchamberResourcesPath}"
    export OPENCHAMBER_SERVICE_DIST_DIR="${openchamberResourcesPath}/web-dist"
    export OPENCHAMBER_SERVICE_REGISTRY_ID="$registry_id"
    export OPENCHAMBER_SERVICE_OPENCODE_CWD="${config.home.homeDirectory}"
    export OPENCHAMBER_SERVICE_BUILTIN_EXTENSIONS_DIR="${openchamberResourcesPath}/app.asar.unpacked/node_modules/@openchamber/web/build/server/built-in-extensions"
    export OPENCHAMBER_SERVICE_KEEP_RUNNING="1"
    export OPENCHAMBER_SERVICE_NOTIFIER="${openchamberResourcesPath}/notifier/openchamber-notifier"
    export OPENCHAMBER_SERVICE_APP_ID="OpenChamber"

    exec "${openchamberExecPath}" --max-semi-space-size=4 --heap-growing-percent=50 "${openchamberEntryPath}"
  '';
in
{
  options.programs.openchamber = {
    enable = lib.mkEnableOption "OpenChamber";
    headless = lib.mkEnableOption "headless mode (skip installing the desktop app)";
    service.enable = lib.mkOption {
      type = lib.types.bool;
      default = isLinux && !cfg.headless;
      description = "Run OpenChamber's background server headlessly via systemd --user (Linux).";
    };
    opencodeServer = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Connect OpenChamber to an external persistent OpenCode server instead of spawning a private instance.";
      };
      host = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Bind address for the persistent OpenCode server.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        default = 4096;
        description = "TCP port for the persistent OpenCode server.";
      };
      manageService = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Manage the persistent OpenCode server via systemd (Linux) or launchd (macOS).";
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf (!cfg.headless) {
        home.packages = [ openchamberPackage ];
      })

      (lib.mkIf serverCfg.enable {
        sops.secrets."opencode/server-password" = {
          sopsFile = ../../secrets/personal.yaml;
        };
      })

      (lib.mkIf (cfg.service.enable && isLinux && !cfg.headless) {
        systemd.user.services.openchamber = {
          Unit = {
            Description = "OpenChamber headless background server";
            After = [
              "network.target"
              "sops-nix.service"
            ]
            ++ lib.optional (
              serverCfg.enable && serverCfg.manageService && config.programs.opencode.enable
            ) "opencode.service";
            Wants = [
              "sops-nix.service"
            ]
            ++ lib.optional (
              serverCfg.enable && serverCfg.manageService && config.programs.opencode.enable
            ) "opencode.service";
          };
          Service = {
            Type = "simple";
            WorkingDirectory = config.home.homeDirectory;
            ExecStart = "${openchamberServiceScript}";
            Restart = "on-failure";
            RestartSec = "5s";
          };
          Install = {
            WantedBy = [ "default.target" ];
          };
        };
      })

      (lib.mkIf (serverCfg.enable && serverCfg.manageService && config.programs.opencode.enable) {
        systemd.user.services.opencode = lib.mkIf isLinux {
          Unit = {
            Description = "OpenCode persistent server";
            After = [
              "network.target"
              "sops-nix.service"
            ];
            Wants = [ "sops-nix.service" ];
          };
          Service = {
            Type = "simple";
            WorkingDirectory = config.home.homeDirectory;
            ExecStart = "${opencodeServeScript}";
            Restart = "on-failure";
            RestartSec = "5s";
          };
          Install = {
            WantedBy = [ "default.target" ];
          };
        };

        launchd.agents.opencode = lib.mkIf isDarwin {
          enable = true;
          config = {
            ProgramArguments = [ "${opencodeServeScript}" ];
            WorkingDirectory = config.home.homeDirectory;
            RunAtLoad = true;
            KeepAlive = true;
            ThrottleInterval = 5;
            ProcessType = "Background";
            StandardOutPath = "${config.home.homeDirectory}/Library/Logs/opencode-server.log";
            StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/opencode-server.log";
          };
        };
      })

      (lib.mkIf config.programs.opencode.enable {
        # OpenChamber writes this folder itself. An external or shared
        # `opencode serve` it connects to cannot receive its plugin at startup.
        programs.opencode.settings.plugins = [
          "${config.home.homeDirectory}/.config/openchamber/plugins/openchamber"
        ];

        # OpenChamber writes opencode.json too (web search choice, model state), so it
        # cannot stay a read-only store link. The real file lives in the state
        # directory. Runs after home-manager links its store copy, then replaces that
        # link with one to the state file. Each switch merges the Nix settings into
        # it, so Nix keys win and keys OpenChamber adds are kept.
        home.activation.opencodeConfigUnlink = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
          link="${config.xdg.configHome}/opencode/opencode.json"
          if [ -L "$link" ] && [ "$(readlink "$link")" = "${config.xdg.stateHome}/opencode/opencode.json" ]; then
            run rm -f "$link"
          fi
        '';

        home.activation.opencodeConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          target="${config.xdg.stateHome}/opencode/opencode.json"
          rendered="${config.xdg.configFile."opencode/opencode.json".source}"
          run mkdir -p "$(dirname "$target")" "${config.xdg.configHome}/opencode"
          run ln -sfn "$target" "${config.xdg.configHome}/opencode/opencode.json"
          tmp="$(mktemp)"
          if [ -f "$target" ]; then
            merge=${pkgs.jq}/bin/jq
            if $merge -s '.[0] * .[1]' "$target" "$rendered" > "$tmp"; then
              chmod 600 "$tmp"
              run mv -f "$tmp" "$target"
            else
              warnEcho "opencode.json: merge failed, kept the existing file"
              rm -f "$tmp"
            fi
          else
            cp "$rendered" "$tmp"
            chmod 600 "$tmp"
            run mv -f "$tmp" "$target"
          fi
        '';
      })
    ]
  );
}
