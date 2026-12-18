{
  self,
  pkgs,
  lib,
}:
let
  naboo = self.nixosConfigurations.naboo.config;
  endor = self.nixosConfigurations.endor.config;

  nabooHm = naboo.home-manager.users.${naboo.my.user.name};
  servarr = naboo.containers.servarr.config;

  failedAssertions =
    name: assertions:
    map (a: "${name}: ${a.message}") (builtins.filter (a: !a.assertion) assertions);

  # Note: work hosts (dagobah, kamino) are excluded here because
  # modules/work/plugins-src.nix uses fetchGit against a private work GitLab repo.
  allFailedAssertions =
    failedAssertions "naboo" naboo.assertions
    ++ failedAssertions "naboo-hm" nabooHm.assertions
    ++ failedAssertions "endor" endor.assertions;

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
      name = "servarr container bind-mounts mullvad account secret read-only";
      ok = naboo.containers.servarr.bindMounts."/run/secrets/mullvad/account".isReadOnly;
      detail = "bindMounts./run/secrets/mullvad/account.isReadOnly";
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
    ++ extractSopsSecrets "naboo-hm" nabooHm.sops.defaultSopsFile nabooHm.sops.secrets;

  sshChecks = {
    naboo = {
      configText = nabooHm.home.file.".ssh/config".text;
      expectedLocalAgent = "/home/cabero/.1password/agent.sock";
      expectedIdentityFile = nabooHm.sops.secrets."ssh/github".path;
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
