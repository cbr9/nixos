{
  pkgs,
  ...
}:
let
  sourceDir = "/data/cabero/Code";
  bundleDir = "${sourceDir}/.bundles";

  bundleScript = pkgs.writeShellScript "git-bundle" ''
    set -uo pipefail

    SOURCE_DIR="${sourceDir}"
    BUNDLE_DIR="${bundleDir}"

    mkdir -p "$BUNDLE_DIR"

    ${pkgs.findutils}/bin/find "$SOURCE_DIR" -name .git -type d | while read -r gitdir; do
      repo=$(dirname "$gitdir")
      relpath="''${repo#$SOURCE_DIR/}"
      dest="$BUNDLE_DIR/$relpath"
      mkdir -p "$(dirname "$dest")"
      if ! ${pkgs.git}/bin/git -C "$repo" bundle create "$dest.bundle" --all 2>/dev/null; then
        ${pkgs.gnutar}/bin/tar -cf "$dest.tar" -C "$(dirname "$repo")" "$(basename "$repo")"
      fi
    done
  '';
in
{
  systemd.services.git-bundle = {
    description = "Bundle git repositories in ${sourceDir}";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = bundleScript;
      User = "cabero";
    };
  };

  systemd.timers.git-bundle = {
    description = "Hourly git bundle timer";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "hourly";
      Persistent = true;
    };
  };
}
