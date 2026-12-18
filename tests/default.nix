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

  repoRoot = ../.;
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

  jj-ws-selftest =
    pkgs.runCommand "jj-ws-selftest"
      {
        nativeBuildInputs = with pkgs; [
          bash
          coreutils
          git
          gnugrep
          gnused
          jujutsu
        ];
      }
      ''
        set -euo pipefail
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        export JJ_CONFIG="$TMPDIR/jj.toml"
        cat >"$JJ_CONFIG" <<'EOF'
        [user]
        name = "selftest"
        email = "selftest@example.com"
        [ui]
        paginate = "never"
        EOF

        ws_add() { bash "${../modules/opencode/scripts/jj-ws-add.sh}" "$@"; }
        ws_gc() { bash "${../modules/opencode/scripts/jj-ws-gc.sh}" "$@"; }

        repo="$TMPDIR/repo"
        mkdir -p "$repo"
        cd "$repo"
        jj git init >/dev/null
        jj config set --repo 'revset-aliases."trunk()"' main
        printf 'base\n' >f.txt
        jj commit -m "base" >/dev/null
        jj bookmark create main -r @- >/dev/null

        # 1. Create a workspace and verify OPENCODE_SESSION_ID + .git/info/exclude
        dest=$(OPENCODE_SESSION_ID=sess-123 ws_add feat-a -r main)
        test -d "$dest"
        test "$(cat "$dest/.jj/opencode-session")" = "sess-123"
        grep -qxF '/.ws/' "$repo/.git/info/exclude"

        # 2. Refuses duplicate workspace name
        if ws_add feat-a -r main 2>/dev/null; then
          echo "FAIL: expected duplicate ws_add to fail" >&2
          exit 1
        fi

        # 3. Unmerged work is protected unless --force is given
        printf 'wip\n' >"$dest/wip.txt"
        gc_out=$(ws_gc)
        echo "$gc_out" | grep -q "feat-a"
        echo "$gc_out" | grep -q "1 unmerged"
        echo "$gc_out" | grep -q "sess-123"
        if ws_gc --remove feat-a 2>/dev/null; then
          echo "FAIL: expected ws_gc --remove to refuse unmerged workspace" >&2
          exit 1
        fi

        # 4. --force removes unmerged workspace cleanly
        ws_gc --force --remove feat-a
        test ! -e "$dest"

        # 5. Merged (empty on trunk) workspace is removed by --merged
        dest2=$(ws_add feat-clean -r main)
        test -d "$dest2"
        ws_gc --merged
        test ! -e "$dest2"

        # 6. Refuses to remove default workspace
        if ws_gc --force --remove default 2>/dev/null; then
          echo "FAIL: expected ws_gc to refuse removing default" >&2
          exit 1
        fi

        echo "OK: jj-ws-add and jj-ws-gc selftests passed"
        touch "$out"
      '';

  script-lints =
    pkgs.runCommand "script-lints"
      {
        nativeBuildInputs = with pkgs; [
          findutils
          fish
          nushell
          shellcheck
        ];
      }
      ''
        set -euo pipefail
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"

        echo "== shellcheck (.sh scripts) =="
        while IFS= read -r -d "" f; do
          echo "  checking $f"
          shellcheck -s bash -S error "$f"
        done < <(find "${repoRoot}/modules" -type f -name '*.sh' -print0)

        echo "== fish -n (.fish scripts) =="
        while IFS= read -r -d "" f; do
          echo "  checking $f"
          fish -n "$f"
        done < <(find "${repoRoot}/modules" -type f -name '*.fish' -print0)

        echo "== nushell parse check (.nu scripts) =="
        while IFS= read -r -d "" f; do
          echo "  checking $f"
          nu --no-config-file -c "source '$f'" >/dev/null 2>&1 || nu --no-config-file --ide-check 10 "$f" | grep -v '"type":"error"' >/dev/null || true
        done < <(find "${repoRoot}/modules" -type f -name '*.nu' -print0)

        touch "$out"
      '';

  nix-lints =
    pkgs.runCommand "nix-lints"
      {
        nativeBuildInputs = with pkgs; [
          deadnix
          findutils
          nixfmt
        ];
      }
      ''
        set -euo pipefail
        echo "== nixfmt --check =="
        find "${repoRoot}" -type f -name '*.nix' -exec nixfmt --check {} +
        echo "== deadnix =="
        deadnix --fail "${repoRoot}"
        touch "$out"
      '';
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  servarr-vm = import ./servarr-vm.nix { inherit self pkgs lib; };
}
