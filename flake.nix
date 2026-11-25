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
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia-greeter = {
      url = "github:noctalia-dev/noctalia-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # No nixpkgs follows: its dependency hashes are baked against its own pin
    openchamber.url = "github:openchamber/openchamber";
    # Releases (v2.x) are cut from the default branch (dev), so following it
    # gives the latest v2. No nixpkgs follows: the bun node_modules hash is
    # fixed against its own nixpkgs pin.
    opencode.url = "github:anomalyco/opencode";
    agent-skills = {
      url = "github:addyosmani/agent-skills";
      flake = false;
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
              age-plugin-yubikey
              yubikey-manager
              pam_u2f
            ];
          };
        }
      );
    };
}
