{
  config,
  ...
}:
{
  programs.fish = {
    enable = true;
    package = config.home-manager.users.cabero.programs.fish.package;
  };
  environment.shells = [ config.home-manager.users.cabero.programs.fish.package ];

  home-manager.users.cabero = {
    imports = [ ./hm.nix ];
  };
}
