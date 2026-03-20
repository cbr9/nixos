{
  pkgs,
  inputs,
  system,
  ...
}:
{
  flakePath = "/home/cabero/Code/nixos";

  sops.secrets."wifi/password" = {
    owner = "root";
    group = "root";
    mode = "0400";
  };

  # Use nixpkgs without helix/yazi overlays to avoid compiling from source
  nixpkgs.pkgs = import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
    overlays = [
      (final: prev: {
        unstable = import inputs.nixpkgs-unstable {
          inherit system;
          config.allowUnfree = true;
        };
      })
    ];
  };

  imports = [
    ./hardware-configuration.nix
    ../../hosts/naboo/xdg.nix
    ../../hosts/naboo/hardware/net.nix
    ../../modules/atuin
    ../../modules/bottom
    ../../modules/direnv
    ../../modules/fish
    ../../modules/fzf
    ../../modules/git
    ../../modules/helix
    ../../modules/lazygit
    ../../modules/nix/nix.nix
    ../../modules/pueue
    ../../modules/nix-index
    ../../modules/ssh
    ../../modules/starship
    ../../modules/restic
    ../../modules/syncthing
    ../../modules/adguardhome
    ../../modules/yazi
    ../../modules/zoxide
  ];

  services.home-assistant = {
    enable = true;
    configDir = "/data/home-assistant/";
    configWritable = true;
    config = {
      default_config = { };
      automation = [
        {
          alias = "Turn on heaters when it's cold outside";
          trigger = [
            {
              trigger = "numeric_state";
              entity_id = "weather.forecast_home";
              attribute = "temperature";
              below = 10;
              for = {
                minutes = 10;
              };
            }
          ];
          condition = [
            {
              condition = "state";
              entity_id = "climate.office_radiator";
              state = "off";
            }
            {
              condition = "state";
              entity_id = "climate.bedroom_radiator";
              state = "off";
            }
            {
              condition = "state";
              entity_id = "climate.living_room_radiator";
              state = "off";
            }
          ];
          action = [
            {
              action = "climate.set_temperature";
              data = {
                temperature = 21.5;
              };
              target = {
                entity_id = [
                  "climate.living_room_radiator"
                  "climate.bedroom_radiator"
                  "climate.office_radiator"
                ];
              };
            }
          ];
          mode = "single";
        }
      ];
    };
    openFirewall = true;
    extraComponents = [
      "tplink_tapo"
      "tplink"
      "switchbot"
      "emulated_kasa"
      "tuya"
      "google"
      "androidtv_remote"
      "androidtv"
      "google_assistant"
      "google_assistant_sdk"
      "group"
    ];
    extraPackages =
      python3Packages: with python3Packages; [
        switchbot-api
        plugp100
        pychromecast
        pytapo
        gtts
        pymetno
      ];

  };

  sops.defaultSopsFile = ../../secrets/personal.yaml;
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

  # If /data is already mounted, ensure tmpfiles runs after it so dirs are
  # created on the HDD, not the root fs. Using only `after` (no `requires`)
  # to avoid pulling in data.mount and bypassing automount.
  systemd.services.systemd-tmpfiles-setup.after = [ "data.mount" ];

  # Boot
  boot.loader.grub.enable = false;
  boot.loader.generic-extlinux-compatible.enable = true;

  # Networking
  networking.hostName = "endor";

  networking.networkmanager = {
    enable = true;

    # 2. Link the decrypted secret file to NetworkManager
    ensureProfiles = {
      profiles =
        let
          token = "::100"; # I need this because stupid Fritz!Box will only let me specify one ipv6 address
        in
        {
          "Ethernet" = {
            connection = {
              id = "Ethernet";
              type = "ethernet";
              interface-name = "end0";
            };
            ipv6 = {
              method = "auto";
              addr-gen-mode = "eui64";
              token = token;
            };
          };
        };
    };
  };

  networking.firewall.enable = true;
  networking.firewall.allowPing = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];

  # Locale
  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";

  # Security
  security.sudo = {
    enable = true;
    execWheelOnly = true;
  };

  services.openssh = {
    enable = false;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "no";
      KbdInteractiveAuthentication = false;
    };
  };

  security.auditd.enable = true;
  security.audit = {
    enable = true;
    # Log all commands executed as root
    rules = [
      "-a exit,always -F arch=b64 -S execve -F euid=0"
    ];
  };

  # User
  users.mutableUsers = true;
  users.users.cabero = {
    createHome = true;
    linger = true; # without this services defined by HM won't work
    isNormalUser = true;
    extraGroups = [
      "input"
      "wheel"
      "networkmanager"
    ];
    shell = pkgs.fish;
  };

  home-manager.users.cabero = {
    home.username = "cabero";
    home.homeDirectory = "/home/cabero";
    home.stateVersion = "25.11";
    home.pointerCursor = {
      package = pkgs.adwaita-icon-theme;
      name = "Adwaita";
      gtk.enable = true;
      size = 24;
    };
    home.sessionVariables.TERMINAL = "alacritty";
    programs.home-manager.enable = true;
    programs.alacritty.enable = true;

    sops = {
      defaultSopsFile = ../../secrets/personal.yaml;
      age.keyFile = "/home/cabero/.config/sops/age/keys.txt";
    };

    programs.git.settings.user.signingkey =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOe0bugU6xBMHw8bIMlvEr9TnZ3S185UkTzRJUcmcW6v";
  };

  environment.systemPackages = with pkgs; [
    git
    wget
    killall
    htop
    libraspberrypi
  ];

  system.stateVersion = "25.11";
}
