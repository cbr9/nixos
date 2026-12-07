{ pkgs, lib }:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "3.6.1";
in
if system == "aarch64-darwin" then
  import ./darwin.nix { inherit pkgs version; }
else if lib.hasSuffix "-linux" system then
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
