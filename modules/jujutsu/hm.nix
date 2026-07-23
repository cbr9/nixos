{
  pkgs,
  lib,
  config,
  ...
}:
let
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
    (pkgs.writers.writePython3Bin "jj-glab" {
      flakeIgnore = [
        "E"
        "W"
        "F"
      ];
    } (builtins.readFile ./jj-glab))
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

  home.file = {
    "${config.programs.jjui.configDir}/themes".source = "${themesSrc}/themes";
  };

  programs.jujutsu = {
    enable = true;
    package = pkgs.jujutsu;
    settings = {
      user = {
        name = "cbr9";
        email = "cabero96@gmail.com";
      };
      ui = {
        editor = "hx";
        default-command = "status";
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
