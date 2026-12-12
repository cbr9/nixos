{
  pkgs,
  lib,
  ...
}:
{
  home.packages =
    with pkgs;
    [
      age-plugin-yubikey
      yubikey-manager # ykman CLI
      pam_u2f # pamu2fcfg for registering keys
      libfido2
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      yubikey-personalization
    ];

  # Deploy age-plugin-yubikey identity stubs for SOPS decryption.
  # These are not secrets — they just tell age which YubiKey PIV slot to use.
  home.file.".config/sops/age/yubikey-identities.txt".source = ./yubikey-identities.txt;
  home.file.".config/Yubico/u2f_keys".source = ./u2f_keys;
}
