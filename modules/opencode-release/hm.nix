{
  config,
  lib,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "2.4.5";
  asset =
    {
      "x86_64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-x64.tar.gz";
        sha256 = "51a439e5522d4dd05c2ac8e97cf3cfddeffdc3d4116f644acb901741d940fdff";
      };
      "aarch64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-arm64.tar.gz";
        sha256 = "d9728b00903624972871c9c19d5c66a1851f8499d532c93666acf5a465454a5e";
      };
      "aarch64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-arm64.zip";
        sha256 = "97077ee772f5ec5f6a5ab9c8365b1022c3fe83368f4aec83d38eb544dfb3400e";
      };
      "x86_64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-x64.zip";
        sha256 = "22dd67fc7d02acae1e9d0a3241fc39212aad43357bfee97bd2344f8da2bf1c86";
      };
    }
    .${system} or null;
  opencode = pkgs.stdenv.mkDerivation {
    pname = "opencode";
    inherit version;
    src = pkgs.fetchurl {
      inherit (asset) url sha256;
    };
    sourceRoot = ".";
    nativeBuildInputs = [
      pkgs.makeWrapper
      pkgs.unzip
    ];
    dontFixup = true;
    installPhase = ''
      install -Dm755 opencode $out/bin/opencode
    '';
    postFixup = ''
      wrapProgram $out/bin/opencode --unset LD_LIBRARY_PATH
    '';
    meta.mainProgram = "opencode";
  };
in
{
  config = lib.mkIf (asset != null) {
    programs.opencode.package = lib.mkDefault opencode;
  };
}
