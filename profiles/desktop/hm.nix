{ inputs, pkgs, ... }:
{
  imports = [
    ../../modules/user/home-gui.nix
    ../../modules/ghostty/hm.nix
    ../../modules/hex/hm.nix
    ../../modules/yubikey/hm.nix
  ];
  home.packages = with inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}; [
    default
    google-antigravity-cli
  ];
}
