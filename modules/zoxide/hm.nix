{ ... }:
{
  home.sessionVariables = {
    _ZO_DATA_DIR = "$HOME/.local/share/zoxide";
  };
  programs.zoxide = {
    enable = true;
    enableNushellIntegration = true;
    options = [
      "--hook prompt"
    ];
  };
}
