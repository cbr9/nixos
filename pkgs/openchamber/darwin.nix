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
        sha256 = "a4adb451db0593e3a8315b400a4d1d042815b5ec7872c9124a770da211cf2232";
      }
    else
      {
        name = "OpenChamber-${version}-mac-x64.zip";
        sha256 = "feb99fbe3a9cf467bdf0dd29dd6e9e83b6f42623acfa897701145c5c1fff4386";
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
