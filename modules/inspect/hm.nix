{
  config,
  lib,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "0.1.1";
  isLinux = lib.hasSuffix "-linux" system;
  isDarwin = lib.hasSuffix "-darwin" system;
  isX86 = system == "x86_64-linux" || system == "x86_64-darwin";
  osTag = if isLinux then "linux" else "macos";
  archTag = if isX86 then "x86_64" else "aarch64";
  sha256 =
    {
      "x86_64-linux" = "99cf4ea2a2a1048d8e9369a6a5a11e5f84ee3f3c706e0bde072f9b2bd44e96ba";
      "aarch64-linux" = "2327c1de10ecf40e5199c15fdc4c4b3c173735640294e779c635f4c15771e4f6";
      "x86_64-darwin" = "51751be22f6128229c5dea30dc54e8816b81eb90b53d42b318b11b3afee831d2";
      "aarch64-darwin" = "e7fed5722af6e14dc668279dd7854109f9778484d48b1a42ead5d2c71b8bb90d";
    }
    .${system};
  name = "inspect-${osTag}-${archTag}";
in
{
  home.packages = lib.optional (sha256 != null) (
    pkgs.stdenv.mkDerivation {
      pname = "inspect";
      inherit version;
      src = pkgs.fetchurl {
        url = "https://github.com/Ataraxy-Labs/inspect/releases/download/v${version}/${name}";
        inherit sha256;
      };
      dontUnpack = true;
      installPhase = "install -Dm755 $src $out/bin/inspect";
    }
  );
}
