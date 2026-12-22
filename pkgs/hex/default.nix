{ pkgs, lib }:
let
  inherit (pkgs.stdenv.hostPlatform) system isLinux;
  version = "3.9.1";
in
if system == "aarch64-darwin" then
  import ./darwin.nix { inherit pkgs version; }
else if isLinux then
  import ./linux.nix {
    inherit
      pkgs
      lib
      version
      system
      ;
  }
else
  null
