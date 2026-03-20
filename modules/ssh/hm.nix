{ ... }:
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    matchBlocks = {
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
