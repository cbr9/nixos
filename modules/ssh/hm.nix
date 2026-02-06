{ ... }:
{
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    matchBlocks = {
      "*" = {
        forwardAgent = true;
      };
      kamino-open-toadfish = {
        user = "cabero";
      };
    };
  };
}
