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
        sha256 = "ff5a4281bdcd0c21eaa562d2c1c72ebafa0c1ff03d4ab701e587516a4cb681f2";
      }
    else
      {
        name = "OpenChamber-${version}-mac-x64.zip";
        sha256 = "4a91bb0ab219e65bdfbd1e6b8855372f47556e7407eea5b4c340b403eabeff60";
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
