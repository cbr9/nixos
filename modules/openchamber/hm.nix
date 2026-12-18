{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.openchamber;
in
{
  options.programs.openchamber = {
    enable = lib.mkEnableOption "OpenChamber";
    headless = lib.mkEnableOption "headless mode (skip installing the desktop app)";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf (!cfg.headless) {
        home.packages = [ pkgs.openchamber.app ];
      })

      (lib.mkIf config.programs.opencode.enable {
        # OpenChamber writes this folder itself. The shared `opencode serve
        # --service` it connects to cannot receive its plugin at startup.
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
