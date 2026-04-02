{
  pkgs,
  ...
}:
{
  programs.jujutsu = {
    enable = true;
    package = pkgs.unstable.jujutsu;
    settings = {
      user = {
        name = "cbr9";
        email = "cabero96@gmail.com";
      };
      ui = {
        editor = "hx";
        default-command = "log";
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
