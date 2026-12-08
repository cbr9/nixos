{ ... }:
{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        # Fixes pairing and connection loops
        Privacy = "device";
        JustWorksRepairing = "always";
        Class = "0x000100";
        FastConnectable = true;
      };
      LE = {
        MinConnectionInterval = 7;
        MaxConnectionInterval = 9;
        ConnectionLatency = 0;
      };
    };

    input = {
      General = {
        UserspaceHID = true;
      };
    };
  };

  boot.extraModprobeConfig = ''
    options bluetooth disable_ertm=1
  '';
}
