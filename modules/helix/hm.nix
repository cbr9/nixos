{
  pkgs,
  ...
}:
{
  imports = [
    ./languages.nix
    ./settings.nix
  ];

  config.programs.helix = {
    enable = true;
    defaultEditor = true;
    package = pkgs.helix;
  };
}
