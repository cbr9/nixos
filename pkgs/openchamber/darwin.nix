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
        sha256 = "a8595d2a8b7b3732866c9e9bec00f8ac35f4c968837448e8e626c0b98d419b70";
      }
    else
      {
        name = "OpenChamber-${version}-mac-x64.zip";
        sha256 = "7b85e8a1182ca0b68152cfc7e5b2e95506a4da14defdc107c4312572d21c0f75";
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
