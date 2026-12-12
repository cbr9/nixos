{
  pkgs,
  version,
}:
let
  asset = {
    file = "macos-arm64.zip";
    sha256 = "dc6046879d69053b1766a3e4dd67eaa85726104b294eae6ef82be9555740a648";
  };
in
pkgs.stdenv.mkDerivation {
  pname = "hex";
  inherit version;
  src = pkgs.fetchurl {
    url = "https://github.com/anomalyco/hex/releases/download/v${version}/hex-${version}-${asset.file}";
    inherit (asset) sha256;
  };
  nativeBuildInputs = [ pkgs.unzip ];
  sourceRoot = ".";
  dontFixup = true;
  installPhase = ''
    mkdir -p $out/Applications $out/bin
    cp -R Hex.app $out/Applications/
    ln -s $out/Applications/Hex.app/Contents/MacOS/hex $out/bin/hex
  '';
}
