{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Work around upstream localsend-1.18.0 wrapper quoting zlib's path literally
  # inside LD_LIBRARY_PATH, which causes libz.so.1 to fail to load.
  localsendFixed = pkgs.symlinkJoin {
    name = "localsend-${pkgs.localsend.version}";
    paths = [ pkgs.localsend ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm "$out/bin/localsend_app"
      makeWrapper "${pkgs.localsend}/bin/localsend_app" "$out/bin/localsend_app" \
        --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ pkgs.zlib ]}"
    '';
    meta.mainProgram = "localsend_app";
  };
in
{
  programs.localsend = {
    enable = true;
    package = localsendFixed;
  };

  home-manager.users.${config.my.user.name}.systemd.user.services.localsend = {
    Unit = {
      Description = "LocalSend file sharing client";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${lib.getExe config.programs.localsend.package} --hidden";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
