{ pkgs, ... }:
{
  services.libinput.enable = true;
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  boot.kernelParams = [ "amdgpu.dc=1" ];
  hardware = {
    amdgpu = {
      initrd.enable = true;
    };
    graphics = {
      enable32Bit = true;
      enable = true;
      extraPackages = with pkgs; [
        libva
        amf
        mesa
      ];
    };
  };
  environment.systemPackages = [ pkgs.amdgpu_top ];

  # Re-reads the GPU's connectors when an HDMI monitor is powered off and back on.
  systemd.services.drm-reprobe = {
    description = "Re-probe the GPU's display connectors";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.systemd}/bin/udevadm trigger --action=change /dev/dri/card1";
    };
  };

  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "drm-reprobe.service" &&
          subject.user == "cabero") {
        return polkit.Result.YES;
      }
    });
  '';
}
