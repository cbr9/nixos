{ modulesPath, ... }:
{
  imports = [
    (modulesPath + "/installer/sd-card/sd-image-aarch64.nix")
  ];

  # The hardware profile replaces the generic image's firmware staging.
  # Explicitly include the loader that reads /boot/extlinux/extlinux.conf.
  hardware.raspberry-pi.firmware.uboot.enable = true;

  # Keep HDMI0 active for monitors/adapters that don't provide EDID at boot.
  hardware.raspberry-pi.configtxt.settings.all.hdmi_force_hotplug = true;

  # This is a persistent installation, usable on USB as well as an SD card.
  # Credentials are provisioned outside the image build.
  sdImage.compressImage = false;
  boot.zfs.forceImportRoot = false;
}
