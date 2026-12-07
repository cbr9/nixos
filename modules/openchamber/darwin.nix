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
        sha256 = "93ab0c71e6623d0c4ae2013a8a81e2fd89d97aaa26bbbddae2f41ed36e74984a";
      }
    else
      {
        name = "OpenChamber-${version}-mac-x64.zip";
        sha256 = "f943d77406fb55f438b1dda081c93ac7fcacd5c3dcbf4b72b417676d1bc3671f";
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
