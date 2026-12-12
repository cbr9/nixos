{
  pkgs,
  lib,
  system,
  ...
}:
let
  isLinux = lib.hasSuffix "-linux" system;
in
{
  fonts = {
    packages = builtins.filter lib.attrsets.isDerivation (builtins.attrValues pkgs.nerd-fonts);
  }
  // lib.optionalAttrs isLinux {
    fontDir.enable = true;
    enableDefaultPackages = true;
  };
}
