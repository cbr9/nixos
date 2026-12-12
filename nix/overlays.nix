{ inputs, system }:
[
  # Custom overlays (must come after app overlays to not be overridden)
  (
    final: prev:
    (import ../pkgs prev)
    // {
      stable = import inputs.nixpkgs-stable {
        inherit system;
        config.allowUnfree = true;
      };
      master = import inputs.nixpkgs-master {
        inherit system;
        config.allowUnfree = true;
      };
      staging = import inputs.nixpkgs-staging {
        inherit system;
        config.allowUnfree = true;
      };
      direnv = prev.direnv.overrideAttrs (_: {
        doCheck = false;
      });
    }
  )

  # App overlays
  inputs.helix.overlays.default
]
