{
  config,
  lib,
  pkgs,
  ...
}:
let
  userName = config.my.user.name;
  legacySteamAppsMount = "/home/${userName}/.local/share/Steam/steamapps:/home/retro/nvme-steam/steamapps:rw";

  # Idempotently enforce WolfSteam isolation in Wolf's mutable config.toml:
  # - Private IPC namespace with 2 GiB /dev/shm (avoid /dev/shm UID 1000 Steam IPC collision).
  # - Remove any previously injected host steamapps bind mount and libraryfolders.vdf entry.
  ensureWolfSteamIsolation = pkgs.writeScript "ensure-wolf-steam-isolation" ''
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
    LEGACY_MOUNT = ${builtins.toJSON legacySteamAppsMount}
    LEGACY_CONTAINER_PATH = "/home/retro/nvme-steam"

    def scan_toml_line(
        line: str, in_delim: str | None, bracket_depth: int = 0
    ) -> tuple[str | None, int]:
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
                if line[i] == "[":
                    bracket_depth += 1
                elif line[i] == "]":
                    bracket_depth = max(0, bracket_depth - 1)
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
        return in_delim, bracket_depth

    def split_toml_sections(text: str) -> list[tuple[str, list[str]]]:
        sections: list[tuple[str, list[str]]] = [("", [])]
        in_delim: str | None = None
        for line in text.splitlines(keepends=True):
            if in_delim is None and re.match(r"^\s*\[", line):
                sections.append((line, []))
            else:
                sections[-1][1].append(line)
            in_delim, _ = scan_toml_line(line, in_delim)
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
                    rhs = line[m.end() :]
                    delim, bdepth = scan_toml_line(rhs, None, 0)
                    while (delim is not None or bdepth > 0) and end + 1 < len(lines):
                        end += 1
                        delim, bdepth = scan_toml_line(lines[end], delim, bdepth)
                    indented = "".join(
                        (indent + l if l.strip() else l)
                        for l in replacement.splitlines(keepends=True)
                    )
                    return lines[:idx] + [indented] + lines[end + 1 :]
            in_delim, _ = scan_toml_line(line, in_delim)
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

    def format_toml_string_list(items: list[str]) -> str:
        if not items:
            return "[]"
        return "[ " + ", ".join(json.dumps(item) for item in items) + " ]"

    def is_legacy_steamapps_mount(entry: str) -> bool:
        return (
            entry == LEGACY_MOUNT
            or f":{LEGACY_CONTAINER_PATH}/steamapps" in entry
        )

    def patch_wolf_steam_config(text: str) -> str:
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

                    mounts = data.get("mounts", [])
                    if isinstance(mounts, list):
                        filtered = [
                            m for m in mounts if not is_legacy_steamapps_mount(str(m))
                        ]
                        if len(filtered) != len(mounts):
                            body = replace_or_append_assignment(
                                body,
                                "mounts",
                                f"mounts = {format_toml_string_list(filtered)}\n",
                            )
                            changed = True
            out.append(header)
            out.extend(body)
        if not changed:
            return text
        updated = "".join(out)
        tomllib.loads(updated)
        return updated

    def remove_vdf_library_entry(content: str, target_path: str) -> str:
        if target_path not in content:
            return content
        # Remove brace-balanced child entry blocks inside "libraryfolders" { ... }
        # whose body references target_path.
        outer_open = content.find("{")
        if outer_open == -1:
            return content
        out = [content[: outer_open + 1]]
        i = outer_open + 1
        n = len(content)
        while i < n:
            m = re.match(r'[ \t\r\n]*"[^"]*"[ \t\r\n]*\{', content[i:])
            if not m:
                out.append(content[i:])
                break
            block_start = i
            j = i + m.end()
            depth = 1
            in_quote = False
            while j < n and depth > 0:
                ch = content[j]
                if ch == '"' and (j == 0 or content[j - 1] != "\\"):
                    in_quote = not in_quote
                elif not in_quote:
                    if ch == "{":
                        depth += 1
                    elif ch == "}":
                        depth -= 1
                j += 1
            if j < n and content[j] == "\n":
                j += 1
            block = content[block_start:j]
            if f'"{target_path}"' not in block:
                out.append(block)
            i = j
        return "".join(out)

    cfg_path = Path("/etc/wolf/cfg/config.toml")
    if cfg_path.exists():
        text = cfg_path.read_text(encoding="utf-8")
        updated = patch_wolf_steam_config(text)
        if updated != text:
            cfg_path.write_text(updated, encoding="utf-8")

    pw = pwd.getpwnam(${builtins.toJSON userName})
    wolf_steam = Path("/etc/wolf/profile-data/user/WolfSteam")
    for rel in (
        ".local/share/Steam/steamapps/libraryfolders.vdf",
        ".local/share/Steam/config/libraryfolders.vdf",
    ):
        vdf_path = wolf_steam / rel
        if not vdf_path.exists():
            continue
        content = vdf_path.read_text(encoding="utf-8")
        updated = remove_vdf_library_entry(content, LEGACY_CONTAINER_PATH)
        if updated != content:
            vdf_path.write_text(updated, encoding="utf-8")
            os.chown(vdf_path, pw.pw_uid, pw.pw_gid)

    nvme_dir = wolf_steam / "nvme-steam"
    folder_vdf = nvme_dir / "libraryfolder.vdf"
    if folder_vdf.exists():
        folder_vdf.unlink()
    if nvme_dir.is_dir():
        try:
            nvme_dir.rmdir()
        except OSError:
            pass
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
  ];

  # Install as 72-wolf.rules (after 60-steam-input.rules / 70-uaccess.rules /
  # 71-seat.rules and before 73-seat-late.rules) so ENV{ID_SEAT}="seat9" and
  # TAG-="uaccess" take effect before systemd applies uaccess ACLs.
  # Lock virtual devices to root:0600 (not group input) so host Steam cannot
  # open them directly via the user's `input` group membership.
  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/72-wolf.rules" ''
      KERNEL=="uinput", SUBSYSTEM=="misc", MODE="0660", GROUP="input", OPTIONS+="static_node=uinput", TAG+="uaccess"
      KERNEL=="uhid", MODE="0660", GROUP="input", TAG+="uaccess"
      SUBSYSTEM=="input",  ATTR{name}=="Wolf *virtual*",  MODE:="0600", GROUP:="root", ENV{ID_SEAT}="seat9", TAG-="uaccess"
      SUBSYSTEMS=="input", ATTRS{name}=="Wolf *virtual*", MODE:="0600", GROUP:="root", ENV{ID_SEAT}="seat9", TAG-="uaccess"
      KERNEL=="hidraw*",   ATTRS{uevent}=="*HID_NAME=Wolf *virtual*", MODE:="0600", GROUP:="root", ENV{ID_SEAT}="seat9", TAG-="uaccess"
    '')
  ];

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
    ${ensureWolfSteamIsolation}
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
