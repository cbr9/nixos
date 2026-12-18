{
  stdenv,
  fetchurl,
  makeWrapper,
  unzip,
}:
let
  system = stdenv.hostPlatform.system;
  version = "2.6.4";
  asset =
    {
      "x86_64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-x64.tar.gz";
        sha256 = "df2551f1e95cb7f2a2582643303693faf09d0cda16689d5f9f7b1ff380bdd170";
      };
      "aarch64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-arm64.tar.gz";
        sha256 = "14416c34a8b777a9f4f1631eb17b6c4d075c0c7b9a715d45eb7782217437af19";
      };
      "aarch64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-arm64.zip";
        sha256 = "48cf893a28a3df18c03a541a2174dfe35fd0cdb316ceb841544500bcfaafc197";
      };
      "x86_64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-x64.zip";
        sha256 = "f96d1a9c8db1c083edcff77414a8ff401449d66f388a817d3492eca99da63a18";
      };
    }
    .${system} or null;
in
if asset == null then
  null
else
  stdenv.mkDerivation {
    pname = "opencode";
    inherit version;
    src = fetchurl {
      inherit (asset) url sha256;
    };
    sourceRoot = ".";
    nativeBuildInputs = [
      makeWrapper
      unzip
    ];
    dontFixup = true;
    installPhase = ''
      install -Dm755 opencode $out/bin/opencode
    '';
    postFixup = ''
      wrapProgram $out/bin/opencode --unset LD_LIBRARY_PATH
    '';
    meta.mainProgram = "opencode";
  }
