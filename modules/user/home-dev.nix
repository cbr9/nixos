{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    unstable.typst
    claude-code
    unstable.gemini-cli
    just
    devenv
  ];
}
