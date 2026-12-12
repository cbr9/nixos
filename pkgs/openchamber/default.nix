{ pkgs, lib }:
let
  inherit (pkgs.stdenv.hostPlatform) system isDarwin;
  version = "2.10.0";
  releaseUrl = "https://github.com/openchamber/openchamber/releases/download/v${version}";
in
if isDarwin then
  import ./darwin.nix {
    inherit
      pkgs
      version
      releaseUrl
      system
      ;
  }
else
  import ./linux.nix {
    inherit
      pkgs
      lib
      version
      releaseUrl
      system
      ;
  }
