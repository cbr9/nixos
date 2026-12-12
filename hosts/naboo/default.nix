{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  flakePath = "/data/cabero/Code/dotfiles";

  imports = import ../../modules/common-system-modules.nix ++ [
    ./base
    ./fonts
    ./gaming
    ./desktop
    ./hardware
    ./hardware-configuration.nix
    ./printing.nix
    ./xdg.nix
    ../../modules/servarr
    ../../modules/1password
    ../../modules/syncthing
    ../../modules/immich
    ../../modules/networking
    ../../modules/paperless-ngx
    ../../modules/fava
  ];

  wifi = {
    ssid = "Mandalore";
    password = "wifi/password";
    ipv6Token = "::100";
  };

  home-manager.users.cabero.imports = [
    ../../modules/user/home-gui.nix
    ../../modules/hex/hm.nix
    ../../modules/openchamber/hm.nix
    {
      home.packages = with inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}; [
        default
        google-antigravity-ide
        google-antigravity-cli
      ];
    }
  ];

  programs.nix-ld.enable = true;
  programs.java = {
    enable = true;
  };
  sops.defaultSopsFile = ../../secrets/personal.yaml;
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  sops.age.plugins = [ pkgs.age-plugin-yubikey ];

  home-manager.users.cabero = {
    sops = {
      defaultSopsFile = ../../secrets/personal.yaml;
      age.keyFile = "/home/cabero/.config/sops/age/keys.txt";
    };

    programs.openchamber.enable = true;

    programs.git.settings.user.signingkey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOe0bugU6xBMHw8bIMlvEr9TnZ3S185UkTzRJUcmcW6v";
  };

  programs.kdeconnect.enable = true;
  programs.localsend = {
    enable = true;
  };
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  # needed for VLC chromecasting
  networking.firewall.allowedTCPPorts = [ 8010 ];

  boot.kernelPackages = pkgs.linuxKernel.packages.linux_7_3;
  boot.kernelModules = [ "i2c-dev" ];
  system.stateVersion = "26.05";
  documentation.man.cache.enable = true;
  powerManagement.enable = true;
  programs.appimage = {
    enable = true;
    binfmt = true;
  };

  services.libinput.enable = true;
  environment = {
    pathsToLink = [ "/libexec" ]; # links /libexec from derivations to /run/current-system/sw
  };

  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
    storageDriver = "btrfs";
    rootless = {
      enable = true;
      setSocketVariable = true;
    };
  };
  services.ddccontrol.enable = true;

  networking.hostName = "naboo";
  networking.interfaces.enp42s0.wakeOnLan.enable = true;
  security.pam.u2f.enable = lib.mkForce false;
  security.pam.services = {
    sudo.u2f.enable = lib.mkForce false;
    login.u2f.enable = lib.mkForce false;
    swaylock.u2f.enable = lib.mkForce false;
    cosmic-greeter.u2f.enable = lib.mkForce false;
  };
  environment.systemPackages = with pkgs; [
    killall
    simple-scan
    jetbrains.idea
    ddcutil
    git
    nodejs
    wget
    openssl
    libnotify
    pkg-config
    gnome-clocks
    pavucontrol
    nautilus
  ];
}
