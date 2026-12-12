{
  inputs,
  lib,
  pkgs,
  config,
  ...
}:
{
  my = {
    host.flakePath = "/data/cabero/Code/nixos";
    profiles = {
      personal.enable = true;
      desktop.enable = true;
    };
    wifi = {
      ssid = "Mandalore";
      password = "wifi/password";
      ipv6Token = "::100";
    };
    services.servarr.externalInterface = "wlp4s0";
  };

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

  home-manager.users.${config.my.user.name} = {
    imports = [
      ../../profiles/personal/hm.nix
      ../../profiles/desktop/hm.nix
      {
        home.packages = with inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}; [
          default
          google-antigravity-ide
          google-antigravity-cli
        ];
      }
    ];

    sops = {
      defaultSopsFile = ../../secrets/personal.yaml;
      age.keyFile = "/home/${config.my.user.name}/.config/sops/age/keys.txt";
    };

    programs.openchamber.enable = true;
  };

  programs.nix-ld.enable = true;
  programs.java = {
    enable = true;
  };
  sops.defaultSopsFile = ../../secrets/personal.yaml;
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  sops.age.plugins = [ pkgs.age-plugin-yubikey ];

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

  networking.interfaces.enp42s0.wakeOnLan.enable = true;
  security.pam.u2f.enable = lib.mkForce false;
  security.pam.services = {
    sudo.u2fAuth = lib.mkForce false;
    login.u2fAuth = lib.mkForce false;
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
