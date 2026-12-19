{
  self,
  pkgs,
  lib,
}:
let
  naboo = self.nixosConfigurations.naboo.config;
  endor = self.nixosConfigurations.endor.config;

  # Evaluate work hosts offline by overriding my.work.pluginsSrc with an empty stub
  # instead of running fetchGit against private work GitLab.
  stubPluginsSrc = pkgs.emptyDirectory;
  dagobah =
    (self.darwinConfigurations.dagobah.extendModules {
      modules = [
        { home-manager.users.cabero.my.work.pluginsSrc = stubPluginsSrc; }
      ];
    }).config;
  kamino =
    (self.homeConfigurations.kamino.extendModules {
      modules = [
        { my.work.pluginsSrc = stubPluginsSrc; }
      ];
    }).config;

  nabooHm = naboo.home-manager.users.${naboo.my.user.name};
  dagobahHm = dagobah.home-manager.users.${dagobah.my.user.name};
  servarr = naboo.containers.servarr.config;

  failedAssertions =
    name: assertions: map (a: "${name}: ${a.message}") (builtins.filter (a: !a.assertion) assertions);

  allFailedAssertions =
    failedAssertions "naboo" naboo.assertions
    ++ failedAssertions "naboo-hm" nabooHm.assertions
    ++ failedAssertions "endor" endor.assertions
    ++ failedAssertions "dagobah" dagobah.assertions
    ++ failedAssertions "dagobah-hm" dagobahHm.assertions
    ++ failedAssertions "kamino" kamino.assertions;

  # Pure Nix config invariants
  invariants = [
    {
      name = "no failed assertions across all hosts";
      ok = allFailedAssertions == [ ];
      detail = lib.concatStringsSep "; " allFailedAssertions;
    }
    # Servarr host networking & NAT invariants
    {
      name = "naboo servarr externalInterface is null (works on both Ethernet and Wi-Fi)";
      ok = naboo.networking.nat.externalInterface == null;
      detail = "got: ${builtins.toJSON naboo.networking.nat.externalInterface}";
    }
    {
      name = "naboo nixos-nat masquerades br-media without pinning oifname";
      ok =
        lib.hasInfix ''iifname { "br-media" }'' naboo.networking.nftables.tables.nixos-nat.content
        && lib.hasInfix "masquerade" naboo.networking.nftables.tables.nixos-nat.content
        && !(lib.hasInfix ''oifname "wlp4s0"'' naboo.networking.nftables.tables.nixos-nat.content);
      detail = naboo.networking.nftables.tables.nixos-nat.content;
    }
    {
      name = "naboo forward-allow permits br-media without pinning oifname and permits docker0";
      ok =
        lib.hasInfix ''iifname { "br-media" }'' naboo.networking.firewall.extraForwardRules
        && !(lib.hasInfix ''iifname { "br-media" } oifname "wlp4s0"'' naboo.networking.firewall.extraForwardRules)
        && lib.hasInfix ''iifname "docker0" accept'' naboo.networking.firewall.extraForwardRules;
      detail = naboo.networking.firewall.extraForwardRules;
    }
    {
      name = "naboo media-forward DNATs and masquerades tailscale0:8080 to br-media";
      ok =
        let
          mf = naboo.networking.nftables.tables.media-forward.content;
        in
        lib.hasInfix ''iifname "tailscale0" tcp dport 8080 dnat to 10.100.0.2'' mf
        && lib.hasInfix ''iifname "tailscale0" oifname "br-media" tcp dport 8080 masquerade'' mf;
      detail = naboo.networking.nftables.tables.media-forward.content;
    }
    # Servarr container VPN & killswitch invariants
    {
      name = "servarr container enables privateNetwork, tun, mullvad, and firewall";
      ok =
        naboo.containers.servarr.privateNetwork
        && naboo.containers.servarr.enableTun
        && servarr.services.mullvad-vpn.enable
        && servarr.networking.firewall.enable;
      detail = "servarr container isolation/VPN flags";
    }
    {
      name = "servarr container egress-killswitch drops by default and only allows wg0-mullvad and mole mark";
      ok =
        let
          ks = servarr.networking.nftables.tables.egress-killswitch.content;
        in
        lib.hasInfix "policy drop;" ks
        && lib.hasInfix ''oifname "wg0-mullvad" accept'' ks
        && lib.hasInfix "meta mark 0x6d6f6c65 accept" ks;
      detail = servarr.networking.nftables.tables.egress-killswitch.content;
    }
    {
      name = "servarr container bind-mounts mullvad and qbittorrent secrets read-only without hardcoded hash";
      ok =
        naboo.containers.servarr.bindMounts."/run/secrets/mullvad/account".isReadOnly
        && naboo.containers.servarr.bindMounts."/run/secrets/qbittorrent/password-pbkdf2".isReadOnly
        &&
          servarr.services.qbittorrent.serverConfig.Preferences.WebUI.Password_PBKDF2
          == "__QBITTORRENT_PASSWORD_PBKDF2__";
      detail = "servarr secret bindMounts or qbittorrent Password_PBKDF2 placeholder";
    }
    # Yazi SFTP filtering invariant
    {
      name = "yazi SFTP keybindings exclude wildcard and Match SSH blocks";
      ok =
        let
          keymap = builtins.toJSON nabooHm.programs.yazi.keymap;
        in
        !(lib.hasInfix "sftp://*" keymap) && !(lib.hasInfix "sftp://Match" keymap);
      detail = "wildcard or Match SSH block leaked into yazi keymap";
    }
    # Fava security invariants (naboo)
    {
      name = "fava binds only to 127.0.0.1, requires nginx auth_basic, and is only exposed on tailscale0";
      ok =
        let
          favaExec = naboo.systemd.services.fava.serviceConfig.ExecStart;
          nginxExtra = naboo.services.nginx.virtualHosts."fava".locations."/".extraConfig;
        in
        lib.hasInfix "--host 127.0.0.1" favaExec
        && lib.hasInfix ''auth_basic "Fava";'' nginxExtra
        && builtins.elem 5000 naboo.networking.firewall.interfaces.tailscale0.allowedTCPPorts
        && !(builtins.elem 5000 naboo.networking.firewall.allowedTCPPorts);
      detail = "fava exposure or auth_basic invariant violated";
    }
    # Endor appliance security & monitoring invariants
    {
      name = "endor SSH is key-only (no password or kbd-interactive auth)";
      ok =
        endor.services.openssh.enable
        && endor.services.openssh.settings.PasswordAuthentication == false
        && endor.services.openssh.settings.KbdInteractiveAuthentication == false;
      detail = "endor openssh authentication settings";
    }
    {
      name = "endor monitoring stack (fan-control, prometheus on 127.0.0.1, grafana) is enabled";
      ok =
        endor.services.fan-control.enable
        && endor.services.prometheus.enable
        && endor.services.prometheus.listenAddress == "127.0.0.1"
        && endor.services.grafana.enable;
      detail = "endor monitoring stack config";
    }
    # WolfSteam library mount & isolation invariants (naboo)
    {
      name = "naboo WolfSteam pre-creates nvme-steam dir and runs ensure-wolf-steam-config";
      ok =
        lib.any (
          r: lib.hasInfix "/etc/wolf/profile-data/user/WolfSteam/nvme-steam" r
        ) naboo.systemd.tmpfiles.rules
        && lib.hasInfix "ensure-wolf-steam-config" naboo.systemd.services.docker-wolf.preStart;
      detail = "docker-wolf preStart or tmpfiles missing WolfSteam NVMe library setup";
    }
    # Persistent OpenCode & OpenChamber server invariants (naboo, dagobah, kamino)
    {
      name = "naboo manages persistent opencode and openchamber systemd user services ordered after sops-nix";
      ok =
        builtins.hasAttr "opencode" nabooHm.systemd.user.services
        && builtins.elem "sops-nix.service" nabooHm.systemd.user.services.opencode.Unit.After
        && builtins.elem "default.target" nabooHm.systemd.user.services.opencode.Install.WantedBy
        && builtins.hasAttr "openchamber" nabooHm.systemd.user.services
        && builtins.elem "opencode.service" nabooHm.systemd.user.services.openchamber.Unit.After
        && builtins.elem "sops-nix.service" nabooHm.systemd.user.services.openchamber.Unit.After
        && builtins.elem "default.target" nabooHm.systemd.user.services.openchamber.Install.WantedBy
        && builtins.hasAttr "opencode/server-password" nabooHm.sops.secrets;
      detail = "naboo systemd.user.services.{opencode,openchamber} or sops secret missing/misconfigured";
    }
    {
      name = "dagobah manages persistent opencode launchd agent and sets OpenChamber env vars";
      ok =
        dagobahHm.launchd.agents.opencode.enable
        && dagobah.launchd.user.envVariables.OPENCODE_HOST == "http://127.0.0.1:4096"
        && dagobah.launchd.user.envVariables.OPENCODE_SKIP_START == "true"
        && builtins.hasAttr "opencode/server-password" dagobahHm.sops.secrets;
      detail = "dagobah launchd opencode agent, OpenChamber env vars, or sops secret misconfigured";
    }
    {
      name = "kamino disables systemd opencode/openchamber service management";
      ok =
        kamino.programs.openchamber.opencodeServer.enable
        && !kamino.programs.openchamber.opencodeServer.manageService
        && !(builtins.hasAttr "opencode" kamino.systemd.user.services)
        && !(builtins.hasAttr "openchamber" kamino.systemd.user.services)
        && builtins.hasAttr "opencode/server-password" kamino.sops.secrets;
      detail = "kamino should not define systemd.user.services.{opencode,openchamber} and should declare sops secret";
    }
  ];

  failedInvariants = builtins.filter (x: !x.ok) invariants;

  # Collect every sops secret declaration across all configs to verify keys exist in secrets/*.yaml
  extractSopsSecrets =
    scope: defaultFile: secrets:
    lib.mapAttrsToList (name: cfg: {
      inherit scope name;
      key = cfg.key;
      sopsFile = baseNameOf (toString (if cfg.sopsFile != null then cfg.sopsFile else defaultFile));
    }) secrets;

  allSopsDeclarations =
    extractSopsSecrets "naboo-os" naboo.sops.defaultSopsFile naboo.sops.secrets
    ++ extractSopsSecrets "naboo-hm" nabooHm.sops.defaultSopsFile nabooHm.sops.secrets
    ++ extractSopsSecrets "dagobah-hm" dagobahHm.sops.defaultSopsFile dagobahHm.sops.secrets
    ++ extractSopsSecrets "kamino-hm" kamino.sops.defaultSopsFile kamino.sops.secrets;

  sshChecks = {
    naboo = {
      configText = nabooHm.home.file.".ssh/config".text;
      expectedLocalAgent = "/home/cabero/.1password/agent.sock";
      expectedIdentityFile = nabooHm.sops.secrets."ssh/github".path;
    };
    dagobah = {
      configText = dagobahHm.home.file.".ssh/config".text;
      expectedLocalAgent = "/Users/cabero/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock";
      expectedIdentityFile = null;
    };
    kamino = {
      configText = kamino.home.file.".ssh/config".text;
      expectedLocalAgent = null;
      expectedIdentityFile = null;
    };
  };

  testSpec = pkgs.writeText "config-invariants-spec.json" (
    builtins.toJSON {
      sopsDeclarations = allSopsDeclarations;
      inherit sshChecks;
    }
  );

  python = pkgs.python3.withPackages (ps: [ ps.pyyaml ]);
in
if failedInvariants != [ ] then
  throw (
    "Config invariant(s) failed:\n"
    + lib.concatMapStringsSep "\n" (x: "- ${x.name}: ${x.detail}") failedInvariants
  )
else
  pkgs.runCommand "config-invariants"
    {
      nativeBuildInputs = [
        python
        pkgs.openssh
      ];
    }
    ''
      python3 - "${testSpec}" "${../secrets}" <<'PY'
      import json
      import os
      import socket
      import subprocess
      import sys
      import tempfile
      import yaml

      spec_path, secrets_dir = sys.argv[1], sys.argv[2]
      with open(spec_path) as f:
          spec = json.load(f)

      # 1. Verify every declared sops secret key exists in its target YAML file
      yaml_cache = {}
      def load_yaml(filename):
          if filename not in yaml_cache:
              path = os.path.join(secrets_dir, filename)
              with open(path) as f:
                  yaml_cache[filename] = yaml.safe_load(f)
          return yaml_cache[filename]

      missing = []
      for decl in spec["sopsDeclarations"]:
          doc = load_yaml(decl["sopsFile"])
          cur = doc
          for part in decl["key"].split("/"):
              if isinstance(cur, dict) and part in cur:
                  cur = cur[part]
              else:
                  missing.append(f'{decl["scope"]}: key "{decl["key"]}" missing from {decl["sopsFile"]}')
                  break
      if missing:
          raise SystemExit("Missing sops keys:\n" + "\n".join(missing))
      print(f"OK: verified {len(spec['sopsDeclarations'])} sops secret declarations")

      # 2. Validate generated ~/.ssh/config syntax and IdentityAgent/IdentityFile behavior via ssh -G
      def ssh_eval(cfg_text, env):
          with tempfile.NamedTemporaryFile("w", delete=False) as tf:
              tf.write(cfg_text)
              cfg_path = tf.name
          try:
              out = subprocess.check_output(
                  ["ssh", "-F", cfg_path, "-G", "github.com"],
                  env=env,
                  stderr=subprocess.PIPE,
                  text=True,
              )
          finally:
              os.unlink(cfg_path)
          parsed = {}
          for line in out.splitlines():
              parts = line.split(None, 1)
              if len(parts) == 2:
                  parsed.setdefault(parts[0], []).append(parts[1])
          return parsed

      with tempfile.TemporaryDirectory() as td:
          sock_path = os.path.join(td, "agent.sock")
          s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
          s.bind(sock_path)
          try:
              base_env = {"PATH": os.environ["PATH"], "HOME": td, "SHELL": "/bin/sh"}
              for host, check in spec["sshChecks"].items():
                  cfg = check["configText"]

                  # Local session (no SSH_CONNECTION)
                  local = ssh_eval(cfg, dict(base_env))
                  if check["expectedLocalAgent"] is not None:
                      got = local.get("identityagent", [None])[0]
                      assert got == check["expectedLocalAgent"], (
                          f"{host} local identityagent: expected {check['expectedLocalAgent']!r}, got {got!r}"
                      )
                  if check["expectedIdentityFile"] is not None:
                      files = local.get("identityfile", [])
                      assert check["expectedIdentityFile"] in files, (
                          f"{host} identityfile: expected {check['expectedIdentityFile']!r} in {files!r}"
                      )

                  # Remote SSH session with forwarded agent
                  remote_env = dict(base_env, SSH_CONNECTION="1 2 3 4", SSH_AUTH_SOCK=sock_path)
                  remote = ssh_eval(cfg, remote_env)
                  if check["expectedLocalAgent"] is not None:
                      got = remote.get("identityagent", [None])[0]
                      assert got == "SSH_AUTH_SOCK", (
                          f"{host} forwarded identityagent: expected 'SSH_AUTH_SOCK', got {got!r}"
                      )
                  print(f"OK: ssh config verified for {host}")
          finally:
              s.close()
      PY
      touch "$out"
    ''
