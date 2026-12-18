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
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia-greeter = {
      url = "github:noctalia-dev/noctalia-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agent-skills = {
      url = "github:addyosmani/agent-skills";
      flake = false;
    };
    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, ... }@inputs:
    let
      mkLib = nixpkgs: nixpkgs.lib.extend (final: _prev: (import ./lib final));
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
        # Endor is an appliance, without the shared Home Manager/dev environment.
        endor = lib.nixosSystem {
          system = "aarch64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            ./modules/options/common.nix
            {
              my.host = {
                name = "endor";
                configType = "nixosConfigurations";
              };
            }
            ./hosts/endor
            ./hosts/endor/image.nix
          ];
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
          sshUser = "root";
          path = inputs.deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.endor;
        };
      };

      packages = forAllSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          custom = import ./pkgs pkgs;
        in
        lib.filterAttrs (_: lib.isDerivation) (
          custom
          // {
            openchamber = custom.openchamber.app;
          }
        )
      );

      formatter = forAllSystems (system: inputs.nixpkgs.legacyPackages.${system}.nixfmt-tree);

      checks = forAllSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
        in
        (inputs.deploy-rs.lib.${system}.deployChecks self.deploy)
        // (import ./tests { inherit self pkgs lib; })
      );

      devShells = forAllSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              inputs.deploy-rs.packages.${system}.deploy-rs
              git-crypt
              nixfmt
              nixd
              git-lfs
              git
              home-manager
              nix-prefetch-github
              age-plugin-yubikey
              yubikey-manager
              pam_u2f
            ];
          };
        }
      );
    };
}
