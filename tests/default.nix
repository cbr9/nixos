{
  self,
  pkgs,
  lib,
}:
let
  jjSkillTest =
    name: scriptDir:
    pkgs.runCommand name
      {
        nativeBuildInputs = with pkgs; [
          bash
          coreutils
          diffutils
          findutils
          gawk
          git
          gnugrep
          gnused
          jujutsu
          python3
        ];
      }
      ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        cp -r "${scriptDir}" "$TMPDIR/scripts"
        chmod -R u+w "$TMPDIR/scripts"
        patchShebangs "$TMPDIR/scripts"
        bash "$TMPDIR/scripts/selftest.sh"
        touch "$out"
      '';
in
{
  lib-unit = import ./lib.nix { inherit pkgs lib; };

  config-invariants = import ./config-invariants.nix { inherit self pkgs lib; };

  endor-fan-control =
    pkgs.runCommand "endor-fan-control-tests"
      {
        nativeBuildInputs = [ pkgs.python3 ];
      }
      ''
        python3 -m unittest discover -s "${../hosts/endor/fan-control}" -v
        touch "$out"
      '';

  jj-consolidate-stack-selftest = jjSkillTest "jj-consolidate-stack-selftest" ../modules/opencode/skills/jj-consolidate-stack/scripts;

  jj-split-commit-selftest = jjSkillTest "jj-split-commit-selftest" ../modules/opencode/skills/jj-split-commit/scripts;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  servarr-vm = import ./servarr-vm.nix { inherit self pkgs lib; };
}
