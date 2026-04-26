{
  pkgs,
  inputs,
  system,
  ...
}:
{
  flakePath = "/home/cabero/Code/nixos";

  imports = import ../../modules/common-system-modules.nix ++ [
    ./hardware-configuration.nix
    ../../modules/adguardhome
    ../../modules/home-assistant
    ../../modules/user
    ../../modules/networking
  ];

  sops.defaultSopsFile = ../../secrets/personal.yaml;
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

  boot.loader.grub.enable = true;

  networking.hostName = "exegol";

  wifi = {
    ssid = "Mandalore";
    password = "wifi/password";
    ipv6Token = "::100";
  };

  networking.firewall.enable = true;
  networking.firewall.allowPing = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";

  security.sudo = {
    enable = true;
    execWheelOnly = true;
  };

  services.openssh.enable = false;
  security.auditd.enable = true;
}
