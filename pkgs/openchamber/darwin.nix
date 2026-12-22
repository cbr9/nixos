{
  pkgs,
  version,
  releaseUrl,
  system,
}:
let
  zip =
    if system == "aarch64-darwin" then
      {
        name = "OpenChamber-${version}-mac-arm64.zip";
        sha256 = "5b274afa086566c94e09fefd9f85a5875118777acbb596997cf596647a381930";
      }
    else
      {
        name = "OpenChamber-${version}-mac-x64.zip";
        sha256 = "a402be7b383927c6f8bb042698bb53951d6833591dc3a1ce595538bf198b9cb9";
      };
in
{
  # The macOS app bundle. Home Manager copies it into ~/Applications.
  app = pkgs.stdenv.mkDerivation {
    pname = "openchamber-app";
    inherit version;
    src = pkgs.fetchurl {
      url = "${releaseUrl}/${zip.name}";
      inherit (zip) sha256;
    };
    nativeBuildInputs = [ pkgs.unzip ];
    sourceRoot = ".";
    # Fixup would rewrite the signed Electron binaries.
    dontFixup = true;
    installPhase = ''
      mkdir -p $out/Applications
      cp -R OpenChamber.app $out/Applications/
    '';
  };
}
