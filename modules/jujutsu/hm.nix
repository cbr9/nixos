{
  pkgs,
  lib,
  config,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  opSshSign =
    if isDarwin then
      "${pkgs._1password-gui}/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
    else
      "${pkgs._1password-gui}/bin/op-ssh-sign";
  themesSrc = pkgs.fetchFromGitHub {
    owner = "vic";
    repo = "tinted-jjui";
    rev = "8a71af48a44dd14983d470b048df8c68c4114a9b";
    hash = "sha256-pVBVOj2Td+RQDI8MkRbeR4H/EXYYbRXkJZBM8KiC7tE=";
  };
in
{
  home.packages = [
    pkgs.diffnav
  ];

  programs.jjui = {
    enable = true;
    settings = {
      ui = {
        theme = "base16-gruvbox-dark";
      };
    };
    configLua = ./config.lua;
  };

  programs.fish.binds."ctrl-j" = {
    command = "set old_tty (stty -g); stty sane; ${lib.getExe config.programs.jjui.package}; stty $old_tty";
    repaint = true;
  };

  programs.nushell.extraConfig = # nu
    ''
      $env.config.keybindings = ($env.config.keybindings | append {
        name: jjui
        modifier: control
        keycode: char_j
        mode: [emacs vi_insert vi_normal]
        event: {
          send: executehostcommand
          cmd: "jjui"
        }
      })
    '';

  home.file = {
    "${config.programs.jjui.configDir}/themes".source = "${themesSrc}/themes";
  };

  programs.jujutsu = {
    enable = true;
    settings = {
      user = {
        name = config.my.user.fullName;
        email = config.my.user.email;
      };
      signing = {
        key = config.my.user.signingKey;
      }
      // lib.optionalAttrs config.my.onePassword.enable {
        sign-all = true;
        backend = "ssh";
        backends.ssh.program = opSshSign;
      };
      ui = {
        editor = "hx";
        default-command = "status";
        merge-editor = "weave";
      };
      merge-tools = {
        weave = {
          program = "weave-driver";
          merge-args = [
            "$base"
            "$left"
            "$right"
            "-o"
            "$output"
            "-l"
            "$marker_length"
            "-p"
            "$path"
          ];
          merge-conflict-exit-codes = [ 1 ];
          merge-tool-edits-conflict-markers = true;
          conflict-marker-style = "git";
        };
      };
      aliases = {
        # Move bookmark along with the working copy commit
        tug = [
          "bookmark"
          "move"
          "--from"
          "heads(::@- & bookmarks())"
          "--to"
          "@-"
        ];
      };
    };
  };
}
