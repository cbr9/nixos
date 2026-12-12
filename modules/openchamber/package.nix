{ pkgs, lib }:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "2.10.0";
  releaseUrl = "https://github.com/openchamber/openchamber/releases/download/v${version}";
  isDarwin = lib.hasSuffix "-darwin" system;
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
