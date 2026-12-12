{
  pkgs,
  lib,
  version,
  releaseUrl,
  system,
}:
let
  isX86 = system == "x86_64-linux";
  deb =
    if isX86 then
      {
        name = "OpenChamber-${version}-linux-amd64.deb";
        sha256 = "3e2ad6909b9c3534fdbbeb94f1ca207302ccc8f0f01b0627143dfa4e97e43da5";
      }
    else
      {
        name = "OpenChamber-${version}-linux-arm64.deb";
        sha256 = "70f71e342bd929cba73a6d8539f680833f27049e093c159af3598137211f70df";
      };
in
{
  app = pkgs.stdenv.mkDerivation {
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
}
