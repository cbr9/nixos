{ ... }:
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    matchBlocks = {
      open-toadfish = {
        user = "cabero";
        hostname = "kamino-open-toadfish";
        forwardAgent = true;
      };
      naboo = {
        user = "cabero";
        hostname = "naboo";
        forwardAgent = true;
      };
      endor = {
        user = "cabero";
        hostname = "endor";
        forwardAgent = true;
      };
    };
  };
}
