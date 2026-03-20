{ pkgs, ... }:
{
  flakePath = "/data/cabero/Code/dotfiles";
  imports = [
    ./base
    ./fonts
    ./desktop
    ./hardware
    ./hardware-configuration.nix
    ./printing.nix
    ./xdg.nix
    ../../modules/user
    ../../modules/1password
    ../../modules/ddcutil
    ./media
    ../../modules/atuin
    ../../modules/bat
    ../../modules/bottom
    ../../modules/awscli
    ../../modules/zellij
    ../../modules/ghostty
    ../../modules/direnv
    ../../modules/fish
    ../../modules/fzf
    ../../modules/git
    ../../modules/helix
    ../../modules/lazygit
    ../../modules/nix
    ../../modules/nushell
    ../../modules/pueue
    ../../modules/nix-index
    ../../modules/ssh
    ../../modules/starship
    ../../modules/syncthing
    ../../modules/yazi
    ../../modules/zoxide
    ../../modules/git-bundle
    ../../modules/yubikey
  ];

  sops.defaultSopsFile = ../../secrets/personal.yaml;
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  sops.age.plugins = [ pkgs.age-plugin-yubikey ];

  home-manager.users.cabero = {
    sops = {
      defaultSopsFile = ../../secrets/personal.yaml;
      age.keyFile = "/home/cabero/.config/sops/age/keys.txt";
    };

    programs.git.settings.user.signingkey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOe0bugU6xBMHw8bIMlvEr9TnZ3S185UkTzRJUcmcW6v";
  };

  programs.gamescope = {
    enable = true;
  };
  programs.steam = {
    enable = true;
  };

  programs.localsend = {
    enable = true;
  };
  services.ollama = {
    enable = true;
  };
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  # needed for VLC chromecasting
  networking.firewall.allowedTCPPorts = [ 8010 ];

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.kernelModules = [ "i2c-dev" ];
  system.stateVersion = "25.11";
  documentation.man.generateCaches = true;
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
  environment.systemPackages = with pkgs; [
    killall
    simple-scan
    ddcutil
    git
    nodejs_24
    wget
    openssl
    libnotify
    pkg-config
    pavucontrol
    gamescope
    nautilus
  ];
}
