{ config, pkgs, ... }:
let
  # Public key only; the private key stays on naboo.
  adminKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGAw3TAohG5qpcrpv0DWJ+i6zbFHJEmmLscrp+pQ4p67"
    config.my.user.signingKey
  ];
in
{
  imports = [
    ./hardware-configuration.nix
    ./monitoring
    ../../modules/tailscale
  ];

  networking.hostName = "endor";
  networking.networkmanager = {
    enable = true;
    wifi.powersave = false;
    ensureProfiles = {
      # Provision this root-only file on the USB root filesystem after flashing.
      # Never put its contents into the repository or a Nix expression.
      environmentFiles = [ "/var/lib/endor/wifi.env" ];
      profiles = {
        "Mandalore-2.4" = {
          connection = {
            id = "Mandalore-2.4";
            type = "wifi";
            autoconnect = true;
            autoconnect-priority = 10;
            autoconnect-retries = 0;
          };
          wifi = {
            ssid = "Mandalore-2.4";
            mode = "infrastructure";
          };
          wifi-security = {
            key-mgmt = "wpa-psk";
            psk = "$password";
          };
          ipv4.method = "auto";
          ipv6.method = "auto";
        };
        Mandalore = {
          connection = {
            id = "Mandalore";
            type = "wifi";
            autoconnect = true;
            autoconnect-priority = 5;
            autoconnect-retries = 0;
          };
          wifi = {
            ssid = "Mandalore";
            mode = "infrastructure";
          };
          wifi-security = {
            key-mgmt = "wpa-psk";
            psk = "$password";
          };
          ipv4.method = "auto";
          ipv6.method = "auto";
        };
      };
    };
  };

  # Key-only LAN SSH bootstraps Tailscale; the phone then connects privately.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
      AllowUsers = [
        config.my.user.name
        "root"
      ];
    };
  };
  users.users.root.openssh.authorizedKeys.keys = adminKeys;
  users.users.${config.my.user.name} = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
    openssh.authorizedKeys.keys = adminKeys;
  };

  environment.systemPackages = [
    (pkgs.writeShellScriptBin "wake-naboo" ''
      exec ${pkgs.wakeonlan}/bin/wakeonlan -i 192.168.178.255 -p 9 2c:f0:5d:74:c9:5f
    '')
  ];

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  services.journald.settings.Journal = {
    SystemMaxUse = "64M";
    RuntimeMaxUse = "16M";
  };
  system.stateVersion = "26.05";
}
