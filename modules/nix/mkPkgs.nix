{
  inputs,
  system,
}:
let
  appOverlays = [
    inputs.helix.overlays.default
    inputs.yazi.overlays.default
  ];
in
import inputs.nixpkgs {
  inherit system;
  config = {
    allowUnfree = true;
  };
  overlays = [
    (final: prev: {
      stable = import inputs.nixpkgs-stable {
        inherit system;
        config.allowUnfree = true;
      };
      master = import inputs.nixpkgs-master {
        inherit system;
        config.allowUnfree = true;
      };
      direnv = prev.direnv.overrideAttrs (_: {
        doCheck = false;
      });
    })
  ]
  ++ appOverlays;
}
