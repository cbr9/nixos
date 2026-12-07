{
  lib,
  pkgs,
  ...
}:
{
  home.packages = builtins.attrValues (import ./package.nix { inherit pkgs lib; });
}
