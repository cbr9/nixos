{
  pkgs,
  ...
}:
{
  programs.fish = {
    enable = true;
    package = pkgs.fish;
  };
  environment.shells = [ pkgs.fish ];
}
