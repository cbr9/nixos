{ ... }:
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      naboo = {
        User = "cabero";
        HostName = "naboo";
        ForwardAgent = true;
      };
      endor = {
        User = "cabero";
        HostName = "endor";
        ForwardAgent = true;
      };
    };
  };
}
