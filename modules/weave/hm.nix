{
  config,
  lib,
  pkgs,
  ...
}:
{
  home.packages = builtins.attrValues (import ./package.nix { inherit pkgs lib; });

  programs.mcp.servers.weave = lib.mkIf config.programs.opencode.enable {
    command = "weave-mcp";
  };

  programs.jujutsu.settings = lib.mkIf config.programs.jujutsu.enable {
    ui.merge-editor = "weave";
    merge-tools.weave = {
      program = "weave-driver";
      merge-args = [
        "$base"
        "$left"
        "$right"
        "-o"
        "$output"
        "-l"
        "$marker_length"
        "-p"
        "$path"
      ];
      merge-conflict-exit-codes = [ 1 ];
      merge-tool-edits-conflict-markers = true;
      conflict-marker-style = "git";
    };
  };
}
