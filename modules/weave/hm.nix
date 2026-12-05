{
  config,
  lib,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "0.7.1";
  isLinux = lib.hasSuffix "-linux" system;
  isDarwin = lib.hasSuffix "-darwin" system;
  isX86 = system == "x86_64-linux" || system == "x86_64-darwin";
  target =
    if isLinux then
      (if isX86 then "x86_64-unknown-linux-gnu" else "aarch64-unknown-linux-gnu")
    else
      (if isX86 then "x86_64-apple-darwin" else "aarch64-apple-darwin");

  sha =
    name:
    {
      "weave-cli-x86_64-unknown-linux-gnu.tar.gz" =
        "5c011163c497a969a5a042af3fc64602fdb2c09198f872d86522de9ec8ad96b1";
      "weave-cli-aarch64-unknown-linux-gnu.tar.gz" =
        "cb85f4afdbb2c3610eb4b7d07165ad09951e710c9d316cdff42c8b5733abda0a";
      "weave-cli-x86_64-apple-darwin.tar.gz" =
        "9120595c017076b1b6c927ac73a1dcf41fd3e7ffcae95fbe7c828c1dea8e213a";
      "weave-cli-aarch64-apple-darwin.tar.gz" =
        "4f559d97ebbb0736c559e122aec7488f47fafa4052a9a7102fa5c70620f9aa6a";
      "weave-driver-x86_64-unknown-linux-gnu.tar.gz" =
        "cab92e62f673212850f5089031c59d381d5bfb3d89d7bfb491647cd3f9fbcd19";
      "weave-driver-aarch64-unknown-linux-gnu.tar.gz" =
        "7d78017704c407941727e61870fa5adacc99c7388d2e74ddb25a4d908c4d247e";
      "weave-driver-x86_64-apple-darwin.tar.gz" =
        "efaa0f3e417a95aaafc7548a40ba8d0b84c5c98802d15ef8e4a330a2878cf157";
      "weave-driver-aarch64-apple-darwin.tar.gz" =
        "7fb6ca5b733b5934decee5430524065ddcb37c027371fa48dd00454dbf8af478";
      "weave-mcp-x86_64-unknown-linux-gnu.tar.gz" =
        "0d9b57be9d025dfe453f31ca04bfb3f92a448357eb1ba0f386218d0718001678";
      "weave-mcp-aarch64-unknown-linux-gnu.tar.gz" =
        "48f378f3004aaf65e00b85ce25636fab4f0ed17d984c977a9eb134e94f4642ca";
      "weave-mcp-x86_64-apple-darwin.tar.gz" =
        "811ee7aec7c0edcc3dbf0d55576f81fded7d6e1c3adb9deb989e299bd11d620a";
      "weave-mcp-aarch64-apple-darwin.tar.gz" =
        "e730dbc35ac55524afa649ca7275a716db690a5b2690f44df58ea62503579fa6";
    }
    .${name};

  mkBin =
    {
      pname,
      tarball,
      binary,
    }:
    pkgs.stdenv.mkDerivation {
      inherit pname version;
      src = pkgs.fetchurl {
        url = "https://github.com/Ataraxy-Labs/weave/releases/download/v${version}/${tarball}";
        sha256 = sha tarball;
      };
      sourceRoot = ".";
      installPhase = "install -Dm755 ${binary} $out/bin/${binary}";
    };
in
{
  home.packages = [
    (mkBin {
      pname = "weave";
      tarball = "weave-cli-${target}.tar.gz";
      binary = "weave";
    })
    (mkBin {
      pname = "weave-driver";
      tarball = "weave-driver-${target}.tar.gz";
      binary = "weave-driver";
    })
    (mkBin {
      pname = "weave-mcp";
      tarball = "weave-mcp-${target}.tar.gz";
      binary = "weave-mcp";
    })
  ];
}
