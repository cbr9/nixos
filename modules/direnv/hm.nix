{ pkgs, ... }:
{
  programs.direnv = {
    enable = true;
    nix-direnv = {
      enable = true;
      package = pkgs.nix-direnv;
    };
    config = {
      global = {
        load_dotenv = true;
      };
    };
  };
}
