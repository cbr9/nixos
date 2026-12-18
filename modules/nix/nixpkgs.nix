{
  config,
  inputs,
  lib,
  system,
  ...
}:
let
  isLinux = lib.hasSuffix "-linux" system;
  isDarwin = lib.hasSuffix "-darwin" system;
  unfreeVar = {
    NIXPKGS_ALLOW_UNFREE = if (config.nixpkgs.config.allowUnfree or false) then "1" else "0";
  };
in
{
  nixpkgs = {
    hostPlatform = lib.mkDefault system;
    config = {
      allowUnfree = true;
    };
    overlays = import ../../nix/overlays.nix { inherit inputs system; };
  };
}
// lib.optionalAttrs isLinux { environment.sessionVariables = unfreeVar; }
// lib.optionalAttrs isDarwin { environment.variables = unfreeVar; }
