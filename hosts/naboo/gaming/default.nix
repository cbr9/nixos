{
  pkgs,
  ...
}:
{
  programs.steam.enable = true;

  programs.gamescope.enable = true;

  # Xbox controller driver
  hardware.xpadneo.enable = true;

  # Games on Whales (Wolf): headless, fully isolated Moonlight streaming server
  # (own virtual Wayland display, virtual audio, and seat9 virtual input).
  systemd.tmpfiles.rules = [
    "d /etc/wolf 0755 root root -"
    "d /tmp/sockets 0755 root root -"
  ];

  # Official 85-wolf.rules: allow Wolf virtual input devices and park them on
  # phantom seat9 (without uaccess) so Moonlight input never leaks into Niri.
  services.udev.extraRules = ''
    KERNEL=="uinput", SUBSYSTEM=="misc", MODE="0660", GROUP="input", OPTIONS+="static_node=uinput", TAG+="uaccess"
    KERNEL=="uhid", MODE="0660", GROUP="input", TAG+="uaccess"
    SUBSYSTEM=="input",  ATTR{name}=="Wolf *virtual*",  MODE="0660", GROUP="input", ENV{ID_SEAT}="seat9", TAG-="uaccess"
    SUBSYSTEMS=="input", ATTRS{name}=="Wolf *virtual*", MODE="0660", GROUP="input", ENV{ID_SEAT}="seat9", TAG-="uaccess"
    KERNEL=="hidraw*",   ATTRS{uevent}=="*HID_NAME=Wolf *virtual*", MODE="0660", GROUP="input", ENV{ID_SEAT}="seat9", TAG-="uaccess"
  '';

  virtualisation.oci-containers = {
    backend = "docker";
    containers.wolf = {
      image = "ghcr.io/games-on-whales/wolf:stable";
      autoStart = true;
      environment = {
        XDG_RUNTIME_DIR = "/tmp/sockets";
        HOST_APPS_STATE_FOLDER = "/etc/wolf";
        # Work around AMD RDNA3 DMABuf modifier (AR24:0x0200000018601b04)
        # caps negotiation failure in Wolf's GStreamer VA-API zero-copy path.
        WOLF_USE_ZERO_COPY = "FALSE";
        # Avoid repeated Tailscale tun interface MAC lookup warnings.
        WOLF_INTERNAL_MAC = "2c:f0:5d:74:c9:5f";
      };
      volumes = [
        "/etc/wolf:/etc/wolf:rw"
        "/tmp/sockets:/tmp/sockets:rw"
        "/var/run/docker.sock:/var/run/docker.sock:rw"
        "/dev:/dev:rw"
        "/run/udev:/run/udev:rw"
      ];
      extraOptions = [
        "--network=host"
        "--device=/dev/dri"
        "--device=/dev/uinput"
        "--device=/dev/uhid"
        "--device-cgroup-rule=c 13:* rmw"
      ];
    };
  };

  # Moonlight / GameStream ports for Wolf (mDNS UDP 5353 is opened by Avahi).
  networking.firewall = {
    allowedTCPPorts = [
      47984
      47989
      48010
    ];
    allowedUDPPorts = [
      47998
      47999
      48000
      48002
      48010
      48100
      48200
    ];
  };

  # Publish Wolf via mDNS so Moonlight auto-discovers naboo on LAN.
  services.avahi.settings.publish = {
    disable-publishing = false;
    disable-user-service-publishing = false;
    publish-addresses = true;
  };

  environment.systemPackages = [
    pkgs.moonlight-qt
  ];
}
