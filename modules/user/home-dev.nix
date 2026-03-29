{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    unstable.typst
    unstable.claude-code
    unstable.gemini-cli
    devenv
  ];
}
