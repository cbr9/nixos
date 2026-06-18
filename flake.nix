{
  inputs = {
    nixpkgs.url = "nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "nixpkgs/nixos-25.11";
    nixpkgs-master.url = "nixpkgs/master";
    nixpkgs-staging.url = "nixpkgs/staging-nixos";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin.url = "github:nix-darwin/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    helix.url = "github:helix-editor/helix";
    niri.url = "github:YaLTeR/niri";
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    jj-starship.url = "github:dmmulroy/jj-starship";
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-lima = {
      url = "github:nixos-lima/nixos-lima";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, ... }@inputs:
    let
      mkLib = nixpkgs: nixpkgs.lib.extend (final: prev: (import ./lib final));
      lib = mkLib inputs.nixpkgs;

      mkNixOSHost = import ./lib/mkNixOSHost.nix { inherit inputs lib; };
      mkHomeManagerHost = import ./lib/mkHomeManagerHost.nix { inherit inputs lib; };
      mkDarwinHost = import ./lib/mkDarwinHost.nix { inherit inputs lib; };

      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = lib.genAttrs supportedSystems;
    in
    {
      nixosConfigurations = {
        naboo = mkNixOSHost {
          system = "x86_64-linux";
          hostname = "naboo";
        };
        endor = mkNixOSHost {
          system = "aarch64-linux";
          hostname = "endor";
        };
        exegol = mkNixOSHost {
          system = "x86_64-linux";
          hostname = "exegol";
        };
        # Lima VM on macOS host. Same module set as the other Linux hosts
        # (common-system-modules + home-manager + sops-nix + work) plus the
        # nixos-lima upstream module for cloud-init / lima-guestagent.
        tatooine = mkNixOSHost {
          system = "aarch64-linux";
          hostname = "tatooine";
          extraModules = [ inputs.nixos-lima.nixosModules.lima ];
        };
      };

      darwinConfigurations = {
        dagobah = mkDarwinHost {
          system = "aarch64-darwin";
          hostname = "dagobah";
        };
      };

      homeConfigurations = {
        kamino = mkHomeManagerHost {
          system = "x86_64-linux";
          hostname = "kamino";
        };
      };

      deploy.nodes.endor = {
        hostname = "endor";
        fastConnection = true;
        profiles.system = {
          user = "root";
          sshUser = "cabero";
          path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.endor;
        };
      };

      checks = forAllSystems (system: inputs.deploy-rs.lib.${system}.deployChecks self.deploy);

      devShells = forAllSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              git-crypt
              nixfmt
              nixd
              git-lfs
              git
              home-manager
              nix-prefetch-github
              inputs.deploy-rs.packages.${system}.deploy-rs
              age-plugin-yubikey
              yubikey-manager
              pam_u2f
            ];
          };
        }
      );
    };
}
