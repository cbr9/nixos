{
  config,
  lib,
  pkgs,
  ...
}:
let
  package = pkgs.hex;
in
{
  home.packages = lib.optional (package != null) package;

  # Read-only: serves recorded meetings to OpenCode over stdio.
  programs.opencode.settings.mcp.hex = lib.mkIf (package != null && config.programs.opencode.enable) {
    type = "local";
    command = [
      "${package}/bin/hex"
      "mcp"
    ];
  };
}
