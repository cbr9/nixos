{
  config,
  lib,
  pkgs,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  version = "3.6.1";
  isDarwin = lib.hasSuffix "-darwin" system;
  asset =
    {
      "x86_64-linux" = {
        file = "linux-x64";
        sha256 = "e0bd0e0806a1d644ac412c62795f12af441688d219904131957c23d5996ad41b";
      };
      "aarch64-linux" = {
        file = "linux-arm64";
        sha256 = "b45da3ffec8e9e303627efec02133bc1a3da5f83a00dd6176f19a16f78a97fb2";
      };
      "aarch64-darwin" = {
        file = "macos-arm64.zip";
        sha256 = "adc9d77c584cfe8bd7e5898b991640a1051160d0559d6d3cb776ef55b0dd4331";
      };
    }
    .${system} or null;
  src = pkgs.fetchurl {
    url = "https://github.com/anomalyco/hex/releases/download/v${version}/hex-${version}-${asset.file}";
    inherit (asset) sha256;
  };
  # Upstream's Linux desktop file and its 512px app icon.
  desktopFile = pkgs.writeText "anomaly.hex.desktop" ''
    [Desktop Entry]
    Type=Application
    Name=Hex
    Comment=Local voice dictation
    Exec=@HEX_BIN@
    Icon=anomaly.hex
    Terminal=false
    Categories=Utility;Accessibility;
    StartupNotify=true
    StartupWMClass=anomaly.hex
    Actions=quit;

    [Desktop Action quit]
    Name=Quit Hex
    Exec=@HEX_BIN@ quit
  '';
  icon = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/anomalyco/hex/v${version}/packaging/linux/icons/hicolor/512x512/apps/anomaly.hex.png";
    sha256 = "1a5a2cihq52v92isn5k67054lf8q7qibqlqk80xk9md4fhj8zcdv";
  };
  package =
    if asset == null then
      null
    else if isDarwin then
      pkgs.stdenv.mkDerivation {
        pname = "hex";
        inherit version src;
        nativeBuildInputs = [ pkgs.unzip ];
        sourceRoot = ".";
        dontFixup = true;
        installPhase = ''
          mkdir -p $out/Applications $out/bin
          cp -R Hex.app $out/Applications/
          ln -s $out/Applications/Hex.app/Contents/MacOS/hex $out/bin/hex
        '';
      }
    else
      pkgs.stdenv.mkDerivation {
        pname = "hex";
        inherit version src;
        dontUnpack = true;
        nativeBuildInputs = [
          pkgs.autoPatchelfHook
          pkgs.makeWrapper
        ];
        buildInputs = [
          pkgs.stdenv.cc.cc.lib
          pkgs.alsa-lib
          pkgs.libxkbcommon
          pkgs.openssl
          pkgs.vulkan-loader
        ];
        runtimeDependencies = [
          pkgs.wayland
          pkgs.libx11
          pkgs.libxcb
          pkgs.libxcursor
          pkgs.libxi
          pkgs.libxkbcommon
        ];
        installPhase = ''
          install -Dm755 $src $out/bin/hex
          install -Dm644 ${desktopFile} $out/share/applications/anomaly.hex.desktop
          substituteInPlace $out/share/applications/anomaly.hex.desktop \
            --replace-fail "@HEX_BIN@" "$out/bin/hex"
          install -Dm644 ${icon} $out/share/icons/hicolor/512x512/apps/anomaly.hex.png
        '';
        # Hex looks these tools up on PATH, and loads these libraries at runtime
        # (dlopen), which autoPatchelf can't see.
        postFixup = ''
          wrapProgram $out/bin/hex \
            --prefix PATH : ${
              lib.makeBinPath [
                pkgs.curl
                pkgs.wl-clipboard
                pkgs.wtype
                pkgs.ffmpeg-headless
              ]
            } \
            --prefix LD_LIBRARY_PATH : ${
              lib.makeLibraryPath [
                pkgs.vulkan-loader
                pkgs.openblas
                pkgs.alsa-lib
                pkgs.wayland
                pkgs.libxkbcommon
                pkgs.fontconfig
                pkgs.libxcb
                pkgs.libx11
                pkgs.libxcursor
                pkgs.libxi
                pkgs.pipewire
                pkgs.libva
              ]
            } \
            --set ALSA_PLUGIN_DIR ${
              pkgs.symlinkJoin {
                name = "hex-alsa-plugins";
                paths = [
                  "${pkgs.pipewire}/lib/alsa-lib"
                  "${pkgs.alsa-plugins}/lib/alsa-lib"
                ];
              }
            }
        '';
      };
in
{
  home.packages = lib.optional (package != null) package;

  # Read-only: serves recorded meetings to OpenCode over stdio.
  programs.opencode.settings.mcp.hex = lib.mkIf (package != null && config.programs.opencode.enable) {
    type = "local";
    command = [
      "${package}/bin/hex"
      "mcp"
    ];
  };
}
