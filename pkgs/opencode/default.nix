{
  stdenv,
  fetchurl,
  makeWrapper,
  unzip,
}:
let
  system = stdenv.hostPlatform.system;
  version = "2.6.7";
  asset =
    {
      "x86_64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-x64.tar.gz";
        sha256 = "528ca8f31e1260ac12e3a1898227637fec5254fd0286f0b56dbe740b8ba87217";
      };
      "aarch64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-arm64.tar.gz";
        sha256 = "0dfa90d9c80b232d017b6d14432306e47ed491eb9e99efdf2a8c2b4e261ee184";
      };
      "aarch64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-arm64.zip";
        sha256 = "d9e33dc8611784f98bfdf290a43fa3cd08c6c3da81e241bea583fe09c728ce51";
      };
      "x86_64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-x64.zip";
        sha256 = "b13e35a091aa5660a878ec47f572665c954259de610bdcbbe8377f2a6ee9350c";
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
