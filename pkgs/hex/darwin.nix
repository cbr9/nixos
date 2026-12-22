{
  pkgs,
  version,
}:
let
  asset = {
    file = "macos-arm64.zip";
    sha256 = "5ff121c1438710d85830904ccf0c7100b607acbdca07272166e6235ff250e277";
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
