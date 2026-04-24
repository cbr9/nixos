{
  config,
  inputs,
  lib,
  system,
  isLinux ? false,
  isDarwin ? false,
  ...
}:
let
  unfreeVar = {
    NIXPKGS_ALLOW_UNFREE = if config.nixpkgs.pkgs.config.allowUnfree then "1" else "0";
  };
in
{
  nixpkgs.pkgs = import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
    overlays = import ../../nix/overlays.nix { inherit inputs system; };
  };
}
// lib.optionalAttrs isLinux { environment.sessionVariables = unfreeVar; }
// lib.optionalAttrs isDarwin { environment.variables = unfreeVar; }
