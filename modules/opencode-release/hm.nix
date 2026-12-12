{
  config,
  lib,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "2.5.1";
  asset =
    {
      "x86_64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-x64.tar.gz";
        sha256 = "44fb9fb3de611c98ea42a1f5b5fc016952044f69afafd392b86f867b64291def";
      };
      "aarch64-linux" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-linux-arm64.tar.gz";
        sha256 = "6afc1b953127381518082622e338aec53d4f11f4840d99c3123e3b8845f23372";
      };
      "aarch64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-arm64.zip";
        sha256 = "f24bb17c7176a9064827b5098d953583aed4df89b01432ae99abfe3e6068e5ca";
      };
      "x86_64-darwin" = {
        url = "https://github.com/anomalyco/opencode/releases/download/v${version}/opencode-darwin-x64.zip";
        sha256 = "efc0f085c91830c1de26c9022b1e0f4e620695a66f0ff4dc6070afa0236d14a2";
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
