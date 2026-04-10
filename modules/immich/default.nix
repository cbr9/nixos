{ pkgs, ... }:

{
  services.immich = {
    enable = true;
    host = "0.0.0.0";
    package = pkgs.immich;
    port = 2283;
    openFirewall = true;
  };
}
