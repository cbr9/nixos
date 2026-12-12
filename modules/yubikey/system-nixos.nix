{
  pkgs,
  config,
  lib,
  ...
}:
{
  options.my.yubikey.pamU2f.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable YubiKey PAM U2F authentication for sudo and login.";
  };

  config = {
    # Smart card daemon for YubiKey communication
    services.pcscd.enable = true;

    # udev rules for YubiKey access
    services.udev.packages = [ pkgs.yubikey-personalization ];

    # Deploy u2f_keys from repo — these are public key handles, not secrets.
    environment.etc."u2f_keys".source = ./u2f_keys;

    # PAM U2F configuration — "sufficient" means YubiKey touch OR password
    security.pam = lib.mkIf config.my.yubikey.pamU2f.enable {
      u2f = {
        enable = true;
        settings = {
          cue = true; # prompt "Please touch your device"
          authfile = "/etc/u2f_keys";
          origin = "pam://u2f";
        };
        control = "sufficient";
      };

      # Enable U2F for relevant PAM services
      services.sudo.u2f.enable = true;
      services.login.u2f.enable = true;
    };
  };
}
