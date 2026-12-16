{
  config,
  lib,
  pkgs,
  ...
}:
let
  userName = config.my.user.name;
  steamAppsMount = "/home/${userName}/.local/share/Steam/steamapps:/home/retro/nvme-steam/steamapps:rw";

  # Idempotently inject the host NVMe steamapps bind mount and private IPC/shm
  # settings into Wolf's mutable config.toml, and register /home/retro/nvme-steam
  # in WolfSteam's libraryfolders.vdf.
  ensureWolfSteamMount = pkgs.writeScript "ensure-wolf-steam-mount" ''
    #!${pkgs.python3}/bin/python3
    import json
    import os
    from pathlib import Path
    import pwd
    import re
    import tomllib

    SHM_SIZE_BYTES = 2 * 1024 * 1024 * 1024  # 2 GiB
    TRIPLE_SQ = "'" * 3
    TRIPLE_DQ = '"' * 3

    def scan_multiline_delim(line: str, in_delim: str | None) -> str | None:
        i = 0
        n = len(line)
        while i < n:
            if in_delim is None:
                if line[i] == "#":
                    break
                if line[i : i + 3] in (TRIPLE_SQ, TRIPLE_DQ):
                    in_delim = line[i : i + 3]
                    i += 3
                    continue
                if line[i] in ("'", '"'):
                    q = line[i]
                    i += 1
                    while i < n:
                        if q == '"' and line[i] == "\\":
                            i += 2
                            continue
                        if line[i] == q:
                            i += 1
                            break
                        i += 1
                    continue
                i += 1
            else:
                if in_delim == TRIPLE_DQ and line[i] == "\\":
                    i += 2
                    continue
                if line[i : i + 3] == in_delim:
                    in_delim = None
                    i += 3
                    continue
                i += 1
        return in_delim

    def split_toml_sections(text: str) -> list[tuple[str, list[str]]]:
        sections: list[tuple[str, list[str]]] = [("", [])]
        in_delim: str | None = None
        for line in text.splitlines(keepends=True):
            if in_delim is None and re.match(r"^\s*\[", line):
                sections.append((line, []))
            else:
                sections[-1][1].append(line)
            in_delim = scan_multiline_delim(line, in_delim)
        return sections

    def replace_or_append_assignment(
        lines: list[str], key: str, replacement: str
    ) -> list[str]:
        key_re = re.compile(rf"^(\s*){re.escape(key)}\s*=")
        in_delim: str | None = None
        for idx, line in enumerate(lines):
            if in_delim is None:
                m = key_re.match(line)
                if m:
                    indent = m.group(1)
                    end = idx
                    delim = scan_multiline_delim(line, None)
                    while delim is not None and end + 1 < len(lines):
                        end += 1
                        delim = scan_multiline_delim(lines[end], delim)
                    indented = "".join(
                        (indent + l if l.strip() else l)
                        for l in replacement.splitlines(keepends=True)
                    )
                    return lines[:idx] + [indented] + lines[end + 1 :]
            in_delim = scan_multiline_delim(line, in_delim)
        indent = ""
        for line in lines:
            if line.strip() and not line.lstrip().startswith("#"):
                indent = line[: len(line) - len(line.lstrip())]
                break
        indented = "".join(
            (indent + l if l.strip() else l)
            for l in replacement.splitlines(keepends=True)
        )
        return lines + [indented]

    def patch_wolf_steam_ipc(text: str) -> str:
        sections = split_toml_sections(text)
        changed = False
        out: list[str] = []
        for header, body in sections:
            stripped_header = header.strip()
            if stripped_header in ("[profiles.apps.runner]", "[apps.runner]"):
                try:
                    data = tomllib.loads("".join(body))
                except tomllib.TOMLDecodeError:
                    data = {}
                if data.get("name") == "WolfSteam":
                    raw_json = data.get("base_create_json")
                    obj = json.loads(raw_json) if raw_json else {}
                    host_cfg = obj.setdefault("HostConfig", {})
                    if (
                        host_cfg.get("IpcMode") != "private"
                        or host_cfg.get("ShmSize", 0) < SHM_SIZE_BYTES
                    ):
                        host_cfg["IpcMode"] = "private"
                        host_cfg["ShmSize"] = max(
                            int(host_cfg.get("ShmSize", 0)), SHM_SIZE_BYTES
                        )
                        rendered = (
                            f"base_create_json = {TRIPLE_SQ}\n"
                            + json.dumps(obj, indent=2)
                            + f"\n{TRIPLE_SQ}\n"
                        )
                        body = replace_or_append_assignment(
                            body, "base_create_json", rendered
                        )
                        changed = True
            out.append(header)
            out.extend(body)
        if not changed:
            return text
        updated = "".join(out)
        tomllib.loads(updated)
        return updated

    cfg_path = Path("/etc/wolf/cfg/config.toml")
    mount = ${builtins.toJSON steamAppsMount}
    if cfg_path.exists():
        text = cfg_path.read_text(encoding="utf-8")
        updated = text
        if mount not in updated:
            pattern = re.compile(
                r"(image = 'ghcr\.io/games-on-whales/steam:fedora'\n\s*mounts = )\[\](\n\s*name = 'WolfSteam')"
            )
            updated, _ = pattern.subn(rf"\1[ '{mount}' ]\2", updated, count=1)
        updated = patch_wolf_steam_ipc(updated)
        if updated != text:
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
