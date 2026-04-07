{ pkgs, ... }:
{
  services.netdata = {
    enable = false;
    package = pkgs.netdataCloud;
  };

}
