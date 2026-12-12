{ modulesPath, ... }:
{
  imports = [
    (modulesPath + "/installer/sd-card/sd-image-aarch64.nix")
  ];

  # This is a persistent installation, usable on USB as well as an SD card.
  # Credentials are provisioned outside the image build.
  sdImage.compressImage = false;
}
