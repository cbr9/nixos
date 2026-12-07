{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.openchamber;
  package = import ./package.nix { inherit pkgs lib; };
in
{
  options.programs.openchamber.enable = lib.mkEnableOption "the OpenChamber desktop app";

  config = lib.mkIf cfg.enable {
    home.packages = [ package.app ];
  };
}
