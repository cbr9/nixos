{
  pkgs,
  version,
}:
let
  asset = {
    file = "macos-arm64.zip";
    sha256 = "adc9d77c584cfe8bd7e5898b991640a1051160d0559d6d3cb776ef55b0dd4331";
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
