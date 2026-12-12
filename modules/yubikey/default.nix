{
  lib,
  isLinux ? false,
  isDarwin ? false,
  ...
}:

{
  imports =
    lib.optionals isLinux [ ./system-nixos.nix ]
    ++ lib.optionals isDarwin [ ./system-darwin.nix ];
}
