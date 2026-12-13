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
      # Required by Zotero 10 until upstream moves off Firefox ESR 140.
      permittedInsecurePackages = [
        "firefox-esr-140-bin-unwrapped-140.17.0esr"
      ];
    };
    overlays = import ../../nix/overlays.nix { inherit inputs system; };
  };
}
// lib.optionalAttrs isLinux { environment.sessionVariables = unfreeVar; }
// lib.optionalAttrs isDarwin { environment.variables = unfreeVar; }
