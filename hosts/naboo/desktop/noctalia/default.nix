{ inputs, pkgs, ... }:
{
  imports = [
    inputs.noctalia-greeter.nixosModules.default
    inputs.noctalia.nixosModules.default
  ];

  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;
    systemd.enable = true;
  };

  services.displayManager.noctalia-greeter = {
    enable = true;

    # Optional configuration
    greeter-args = "--session niri";
    settings = {
      cursor = {
        theme = "Bibata-Modern-Ice";
        size = 24;
        path = "${pkgs.bibata-cursors}/share/icons";
      };
      keyboard = {
        layout = "us";
      };
    };
  };

  home-manager.users.cabero = {
    imports = [
      inputs.noctalia.homeModules.default
    ];

    programs.noctalia = {
      systemd.enable = true;
      enable = true;
      settings = ./settings.toml;
    };
  };
}
