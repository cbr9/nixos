{
  pkgs,
  config,
  lib,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    yubikey-manager
  ];

  # Deploy u2f_keys to /etc for PAM (avoids privilege drop issues with per-user files)
  environment.etc."u2f_keys".source = ./u2f_keys;

  # Add YubiKey U2F to sudo PAM using full nix store path
  security.pam.services.sudo_local.text = ''
    auth       sufficient     ${pkgs.pam_u2f}/lib/security/pam_u2f.so cue authfile=/etc/u2f_keys origin=pam://u2f
  '';
}
