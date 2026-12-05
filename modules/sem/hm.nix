{
  config,
  lib,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "0.30.1";
  isLinux = lib.hasSuffix "-linux" system;
  isDarwin = lib.hasSuffix "-darwin" system;
  isX86 = system == "x86_64-linux" || system == "x86_64-darwin";
  osTag = if isLinux then "linux" else "darwin";
  archTag = if isX86 then "x86_64" else "arm64";
  sha256 =
    {
      "x86_64-linux" = "a673a8448d24294ea63c2a366dbc425beeb63b7653322094f6b4d4345406ffb9";
      "aarch64-linux" = "336193dfe156d05eaa9b06c41f69d8798221e29351bc9373f5279c914a9af36e";
      "x86_64-darwin" = "60a6794e43bd4c82c78fe28e7ad69a1ed2a6355bdf11f787bcfb2832ffbef0e3";
      "aarch64-darwin" = "546aa481a0ea34721dc5fa96442ee4792fa2fd64e9e4f8ee3bbc42454344f96f";
    }
    .${system};
in
{
  home.packages = lib.optional (sha256 != null) (
    pkgs.stdenv.mkDerivation {
      pname = "sem";
      inherit version;
      src = pkgs.fetchurl {
        url = "https://github.com/Ataraxy-Labs/sem/releases/download/v${version}/sem-${osTag}-${archTag}.tar.gz";
        inherit sha256;
      };
      sourceRoot = ".";
      installPhase = "install -Dm755 sem $out/bin/sem";
    }
  );
}
