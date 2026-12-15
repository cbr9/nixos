{
  config,
  lib,
  pkgs,
  ...
}:
let
  userName = config.my.user.name;
  steamAppsMount = "/home/${userName}/.local/share/Steam/steamapps:/home/retro/nvme-steam/steamapps:rw";

  # Idempotently inject the host NVMe steamapps bind mount into Wolf's mutable
  # config.toml and register /home/retro/nvme-steam in WolfSteam's libraryfolders.vdf.
  ensureWolfSteamMount = pkgs.writeScript "ensure-wolf-steam-mount" ''
    #!${pkgs.python3}/bin/python3
    import os
    from pathlib import Path
    import pwd
    import re

    cfg_path = Path("/etc/wolf/cfg/config.toml")
    mount = ${builtins.toJSON steamAppsMount}
    if cfg_path.exists():
        text = cfg_path.read_text(encoding="utf-8")
        if mount not in text:
            pattern = re.compile(
                r"(image = 'ghcr\.io/games-on-whales/steam:fedora'\n\s*mounts = )\[\](\n\s*name = 'WolfSteam')"
            )
            updated, count = pattern.subn(rf"\1[ '{mount}' ]\2", text, count=1)
            if count:
                cfg_path.write_text(updated, encoding="utf-8")

    pw = pwd.getpwnam(${builtins.toJSON userName})
    wolf_steam = Path("/etc/wolf/profile-data/user/WolfSteam")
    nvme_dir = wolf_steam / "nvme-steam"
    folder_vdf = nvme_dir / "libraryfolder.vdf"
    if nvme_dir.is_dir() and not folder_vdf.exists():
        folder_vdf.write_text(
            '"libraryfolder"\n{\n\t"contentid"\t\t"3786650866149046404"\n\t"label"\t\t"NVMe"\n}\n',
            encoding="utf-8",
        )
        os.chown(folder_vdf, pw.pw_uid, pw.pw_gid)

    nvme_entry = (
        '\t"1"\n'
        '\t{\n'
        '\t\t"path"\t\t"/home/retro/nvme-steam"\n'
        '\t\t"label"\t\t"NVMe"\n'
        '\t\t"contentid"\t\t"3786650866149046404"\n'
        '\t\t"totalsize"\t\t"0"\n'
        '\t\t"update_clean_bytes_tally"\t\t"0"\n'
        '\t\t"time_last_update_verified"\t\t"0"\n'
        '\t\t"apps"\n'
        '\t\t{\n'
        '\t\t}\n'
        '\t}\n'
    )
    for rel in (
        ".local/share/Steam/steamapps/libraryfolders.vdf",
        ".local/share/Steam/config/libraryfolders.vdf",
    ):
        vdf_path = wolf_steam / rel
        if not vdf_path.exists():
            continue
        content = vdf_path.read_text(encoding="utf-8")
        if "/home/retro/nvme-steam" in content:
            continue
        idx = content.rfind("}")
        if idx != -1:
            vdf_path.write_text(content[:idx] + nvme_entry + content[idx:], encoding="utf-8")
            os.chown(vdf_path, pw.pw_uid, pw.pw_gid)
  '';
in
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
    # Pre-create parent dir owned by UID 1000 so Docker doesn't create it as root
    # and Steam can write libraryfolder.vdf inside /home/retro/nvme-steam.
    "d /etc/wolf/profile-data/user/WolfSteam/nvme-steam 0755 ${userName} users -"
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

  systemd.services.docker-wolf.preStart = lib.mkAfter ''
    ${ensureWolfSteamMount}
  '';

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
