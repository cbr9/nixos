{ lib, ... }:
{
  options.my = {
    user = {
      name = lib.mkOption {
        type = lib.types.str;
        default = "cabero";
        description = "Primary username for this host.";
      };
      fullName = lib.mkOption {
        type = lib.types.str;
        default = "Andres Cabero Busto";
        description = "Full name used for VCS identities.";
      };
      email = lib.mkOption {
        type = lib.types.str;
        default = "cabero96@gmail.com";
        description = "Email address used for VCS identities.";
      };
      signingKey = lib.mkOption {
        type = lib.types.str;
        default = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOe0bugU6xBMHw8bIMlvEr9TnZ3S185UkTzRJUcmcW6v";
        description = "SSH public key used for git and jujutsu commit signing.";
      };
    };

    host = {
      name = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Hostname / flake configuration attribute name.";
      };
      configType = lib.mkOption {
        type = lib.types.enum [
          "nixosConfigurations"
          "darwinConfigurations"
          "homeConfigurations"
        ];
        default = "nixosConfigurations";
        description = "Flake output attribute holding this host's configuration.";
      };
      flakePath = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Path to the flake directory on this host.";
      };
    };

    profiles = {
      personal.enable = lib.mkEnableOption "personal environment configuration";
      work.enable = lib.mkEnableOption "work (work) environment configuration";
      desktop.enable = lib.mkEnableOption "graphical desktop applications and integrations";
    };

    onePassword.enable = lib.mkEnableOption "1Password SSH agent and commit signing integration";

    theme = {
      name = lib.mkOption {
        type = lib.types.str;
        default = "gruvbox-dark";
        description = "Logical colorscheme identifier shared across modules.";
      };
      cursor = {
        name = lib.mkOption {
          type = lib.types.str;
          default = "Adwaita";
          description = "Cursor theme name on Linux desktops.";
        };
        size = lib.mkOption {
          type = lib.types.int;
          default = 24;
          description = "Cursor theme size on Linux desktops.";
        };
      };
    };
  };
}
