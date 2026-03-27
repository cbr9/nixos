{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    unstable.typst
    claude-code
    unstable.gemini-cli
    devenv
  ];
}
