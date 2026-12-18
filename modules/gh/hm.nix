{ ... }:
{
  sops.secrets."github/token" = {
    sopsFile = ../../secrets/personal.yaml;
  };

  my.sopsEnv.GH_TOKEN = "github/token";

  programs.gh = {
    enable = true;
  };
}
