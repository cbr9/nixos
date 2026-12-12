{
  lib,
  system,
  ...
}:
let
  isLinux = lib.hasSuffix "-linux" system;
  isDarwin = lib.hasSuffix "-darwin" system;
in
{
  imports =
    lib.optionals isLinux [ ./system-nixos.nix ]
    ++ lib.optionals isDarwin [ ./system-darwin.nix ];
}
