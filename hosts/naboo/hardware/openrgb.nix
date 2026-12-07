{ ... }:
let
  red = "ff0000";
in
{
  services.hardware.openrgb = {
    enable = true;
    motherboard = "amd";
    extraArgs = [
      "--mode static"
      "--color ${red}"
    ];
  };
}
