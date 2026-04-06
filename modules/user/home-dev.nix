{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    unstable.typst
    unstable.claude-code
    devenv
  ];
}
