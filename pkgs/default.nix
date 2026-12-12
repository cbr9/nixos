pkgs:
let
  weavePkgs = pkgs.callPackage ./weave { };
in
{
  sem = pkgs.callPackage ./sem { };
  inspect = pkgs.callPackage ./inspect { };
  openchamber = import ./openchamber {
    inherit pkgs;
    inherit (pkgs) lib;
  };
  hex = import ./hex {
    inherit pkgs;
    inherit (pkgs) lib;
  };
  opencode-release = pkgs.callPackage ./opencode { };
  weave = weavePkgs.weave;
  weave-driver = weavePkgs.weave-driver;
  weave-mcp = weavePkgs.weave-mcp;
}
