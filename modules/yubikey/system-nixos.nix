{
  pkgs,
  config,
  lib,
  ...
}:
{
  # Smart card daemon for YubiKey communication
  services.pcscd.enable = true;

  # udev rules for YubiKey access
  services.udev.packages = [ pkgs.yubikey-personalization ];

  # Deploy u2f_keys from repo — these are public key handles, not secrets.
  environment.etc."u2f_keys".source = ./u2f_keys;

  # PAM U2F configuration — "sufficient" means YubiKey touch OR password
  security.pam.u2f = {
    enable = true;
    settings = {
      cue = true; # prompt "Please touch your device"
      authfile = "/etc/u2f_keys";
      origin = "pam://u2f";
    };
    control = "sufficient";
  };

  # Enable U2F for relevant PAM services
  security.pam.services.sudo.u2fAuth = true;
  security.pam.services.login.u2fAuth = true;
  security.pam.services.swaylock.u2fAuth = true;
  security.pam.services.cosmic-greeter.u2fAuth = true;
}
