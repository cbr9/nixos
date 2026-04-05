{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.services.ollama;
in
{
  services.ollama = {
    enable = true;
    host = "0.0.0.0";
    port = 11434;
    package = pkgs.ollama-rocm;
    environmentVariables = {
      HSA_OVERRIDE_GFX_VERSION = "11.0.2";
    };
  };

  networking.firewall.allowedTCPPorts = [ cfg.port ];
}
