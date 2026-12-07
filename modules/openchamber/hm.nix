{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.openchamber;
  system = pkgs.stdenv.hostPlatform.system;
  isLinux = lib.hasSuffix "-linux" system;
  isDarwin = lib.hasSuffix "-darwin" system;
  isX86 = system == "x86_64-linux";

  version = "2.9.0";
  releaseUrl = "https://github.com/openchamber/openchamber/releases/download/v${version}";

  appImage =
    if isX86 then
      {
        name = "OpenChamber-${version}-linux-x86_64.AppImage";
        sha256 = "11285ffe665ea10ef9228f9bfe2e4a553f5b922ab9b6f18184eef90996964702";
      }
    else
      {
        name = "OpenChamber-${version}-linux-arm64.AppImage";
        sha256 = "1dd7955a7d77edfff56f0e835a81e177b28216012b1da571a608925a32903460";
      };

  macZip =
    if system == "aarch64-darwin" then
      {
        name = "OpenChamber-${version}-mac-arm64.zip";
        sha256 = "93ab0c71e6623d0c4ae2013a8a81e2fd89d97aaa26bbbddae2f41ed36e74984a";
      }
    else
      {
        name = "OpenChamber-${version}-mac-x64.zip";
        sha256 = "f943d77406fb55f438b1dda081c93ac7fcacd5c3dcbf4b72b417676d1bc3671f";
      };

  deb =
    if isX86 then
      {
        name = "OpenChamber-${version}-linux-amd64.deb";
        sha256 = "4df695edbf359e8f070b6c9e11de645e1b7c862b9934caedbea52ef870bdacca";
      }
    else
      {
        name = "OpenChamber-${version}-linux-arm64.deb";
        sha256 = "091e87ba453fbc08641d2bdedd1a732c23455ed22485d1b3469d31166925b532";
      };

  desktop = pkgs.stdenv.mkDerivation {
    pname = "openchamber";
    inherit version;
    src = pkgs.fetchurl {
      url = "${releaseUrl}/${deb.name}";
      inherit (deb) sha256;
    };
    nativeBuildInputs = [
      pkgs.dpkg
      pkgs.autoPatchelfHook
      pkgs.makeWrapper
    ];
    buildInputs = [
      pkgs.glib
      pkgs.gtk3
      pkgs.nss
      pkgs.nspr
      pkgs.alsa-lib
      pkgs.cups
      pkgs.libxkbcommon
      pkgs.mesa
      pkgs.libglvnd
      pkgs.pango
      pkgs.cairo
      pkgs.atk
      pkgs.gdk-pixbuf
    ];
    unpackPhase = "dpkg-deb -x $src .";
    installPhase = ''
      mkdir -p $out/lib/openchamber $out/bin $out/share/applications $out/share/icons/hicolor/512x512/apps
      cp -r opt/OpenChamber/. $out/lib/openchamber/
      # Chromium dlopens libEGL/libGL at runtime; without the driver paths it
      # falls back to software compositing (--use-gl=disabled), which is slow.
      # Pinned to this build's Mesa rather than /run/opengl-driver, which changes
      # on every switch and crashes a running instance.
      makeWrapper $out/lib/openchamber/openchamber $out/bin/openchamber \
        --prefix LD_LIBRARY_PATH : "${
          lib.makeLibraryPath [
            pkgs.libglvnd
            pkgs.mesa
          ]
        }"
      # Desktop entry (from the .deb) so launchers show OpenChamber.
      if [ -f usr/share/applications/openchamber.desktop ]; then
        cp usr/share/applications/openchamber.desktop $out/share/applications/openchamber.desktop
        substituteInPlace $out/share/applications/openchamber.desktop \
          --replace "/opt/OpenChamber/openchamber" "$out/bin/openchamber"
      fi
      if [ -f usr/share/icons/hicolor/512x512/apps/openchamber.png ]; then
        cp usr/share/icons/hicolor/512x512/apps/openchamber.png $out/share/icons/hicolor/512x512/apps/openchamber.png
      fi
    '';
    meta.mainProgram = "openchamber";
  };

  # The macOS app bundle. Home Manager copies it into ~/Applications.
  macApp = pkgs.stdenv.mkDerivation {
    pname = "openchamber-app";
    inherit version;
    src = pkgs.fetchurl {
      url = "${releaseUrl}/${macZip.name}";
      inherit (macZip) sha256;
    };
    nativeBuildInputs = [ pkgs.unzip ];
    sourceRoot = ".";
    # Fixup would rewrite the signed Electron binaries.
    dontFixup = true;
    installPhase = ''
      mkdir -p $out/Applications
      cp -R OpenChamber.app $out/Applications/
    '';
  };

  # The OpenCode server bundled in the .deb. It only runs `opencode serve`.
  opencode = pkgs.stdenv.mkDerivation {
    pname = "opencode";
    inherit version;
    src = pkgs.fetchurl {
      url = "${releaseUrl}/${deb.name}";
      inherit (deb) sha256;
    };
    nativeBuildInputs = [
      pkgs.dpkg
      pkgs.makeWrapper
    ];
    unpackPhase = "dpkg-deb -x $src .";
    installPhase = ''
      mkdir -p $out/lib/opencode $out/bin
      cp -r opt/OpenChamber/resources/opencode-server/. $out/lib/opencode/
      makeWrapper ${pkgs.nodejs}/bin/node $out/bin/opencode \
        --add-flags $out/lib/opencode/serve.mjs \
        --set SSL_CERT_FILE ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt \
        --set NODE_EXTRA_CA_CERTS ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
    '';
    meta.mainProgram = "opencode";
  };
in
{
  options.programs.openchamber.enable = lib.mkEnableOption "the OpenChamber desktop app";

  config = lib.mkMerge [

    (lib.mkIf (cfg.enable && isLinux) {
      home.packages = [ desktop ];
    })

    (lib.mkIf (cfg.enable && isDarwin) {
      home.packages = [ macApp ];
    })
  ];
}
