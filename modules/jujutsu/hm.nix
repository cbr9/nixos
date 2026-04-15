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
    rev = "main";
    hash = "sha256-iPo7zAsd57NR5kXUdtNG06ziQti9XkI/3TisZ9eYmQw=";
  };
in
{
  home.packages = with pkgs; [ jjui ];

  programs.jjui = {
    enable = true;
    settings = {
      ui = {
        theme = "base16-gruvbox-dark";
      };
    };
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
