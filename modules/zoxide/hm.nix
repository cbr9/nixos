{ ... }:
{
  programs.zoxide = {
    enable = true;
    enableNushellIntegration = true;
    options = [
      "--hook prompt"
    ];
  };
}
