{
  config,
  lib,
  ...
}:
let
  cfg = config.services.open-webui;
  ollamaPort = config.services.ollama.port;
in
{
  services.open-webui = {
    enable = true;
    host = "0.0.0.0";
    port = 8081;
    environment = {
      OLLAMA_BASE_URL = lib.mkDefault "http://127.0.0.1:${toString ollamaPort}";
    };
  };

  networking.firewall.allowedTCPPorts = lib.mkIf cfg.enable [ cfg.port ];
}
