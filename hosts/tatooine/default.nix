{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Used by modules/options.nix; consumed by various modules for runtime paths.
  flakePath = "/Users/cabero/Code/nixos";

  imports = import ../../modules/common-system-modules.nix ++ [
    ../../modules/work
  ];

  # nixos-lima creates the lima user imperatively via cloud-init; keep mutable
  # users so nixos-rebuild does not wipe it.
  services.lima.enable = true;

  services.openssh.enable = true;
  security.sudo.wheelNeedsPassword = false;
  programs.nix-ld.enable = true;

  environment.variables = {
    SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
  };

  # modules/work/shared.nix uses builtins.fetchGit against the private
  # work-claude-plugins repo. fetchGit uses libgit2 internally, which only
  # honors $HOME/.netrc — Nix's `netrc-file` setting is for the HTTP fetcher
  # (substituters, fetchurl) and is ignored by fetchGit. Under `sudo nh`,
  # eval runs as root, so we surface the Mac's sops-rendered netrc at
  # /root/.netrc via a symlink. The Mac netrc resolves through the TMPDIR
  # mount declared in ~/.lima/nixos/lima.yaml.
  systemd.tmpfiles.rules = [
    "L+ /root/.netrc - - - - /Users/cabero/.netrc"
  ];

  # Still useful for the HTTP fetcher (substituter auth, fetchurl from gitlab
  # release pages, etc) — cheap to keep.
  nix.settings.netrc-file = "/Users/cabero/.netrc";

  # --- Lima boot/fs layout (matches nixos-lima v0.2 qcow2 image) -------------
  boot.loader.grub = {
    device = "nodev";
    efiSupport = true;
    efiInstallAsRemovable = true;
  };

  fileSystems."/boot" = {
    device = lib.mkForce "/dev/vda1";
    fsType = "vfat";
  };
  fileSystems."/home/cabero.guest" = {
    device = "/mnt/lima-tatooine-persistence/home";
    fsType = "none";
    options = [
      "bind"
      "noatime"
    ];
    depends = [ "/mnt/lima-tatooine-persistence" ];
  };
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    autoResize = true;
    fsType = "ext4";
    options = [
      "noatime"
      "nodiratime"
      "discard"
    ];
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;

  # --- Audio: virtio-sound from the Lima VZ driver ----------------------------
  # The VZ driver in Lima 2.1.1 exposes one virtio-sound *output* device.
  # The kernel module is autoloaded once the device appears, but we list it
  # explicitly so it's available even before udev settles.
  boot.kernelModules = [ "virtio_snd" ];

  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
  };

  # --- User overrides --------------------------------------------------------
  # modules/user/default.nix declares users.users.cabero with
  # isNormalUser=true, createHome=true, home=/home/cabero (HM default) — all
  # of which collide with lima-init's imperative user (uid 502, home
  # /home/cabero.guest). Force values to match what lima-init creates so
  # NixOS doesn't rewrite /etc/passwd and orphan ~/.ssh/authorized_keys.
  # extraGroups is a list so `audio` here merges with the common module's
  # list rather than replacing it.
  users.users.cabero = {
    isNormalUser = lib.mkForce false;
    isSystemUser = lib.mkForce true;
    uid = lib.mkForce 502;
    group = lib.mkForce "users";
    home = lib.mkForce "/home/cabero.guest";
    createHome = lib.mkForce false;
    # Override modules/user/default.nix's pkgs.nushell. fish is already
    # enabled at the system level via modules/fish, so chsh-equivalent
    # changes happen on the next switch.
    shell = lib.mkForce config.home-manager.users.cabero.programs.fish.package;
    extraGroups = [ "audio" ];
  };

  # The `audio` group's GID is reserved by ids.nix but no module declares it as
  # users.groups.audio, so `extraGroups = [ "audio" ]` above would be a no-op
  # under mutableUsers=true without this. Declare it so update-users-groups.pl
  # writes the membership to /etc/group.
  users.groups.audio.members = [ "cabero" ];

  # Match modules/user/default.nix's default homeDirectory to lima's reality.
  home-manager.users.cabero.home.homeDirectory = lib.mkForce "/home/cabero.guest";

  # Use the age key derived from the VM's SSH host key. The private key is
  # stored at ~/.config/sops/age/keys.txt and was derived via ssh-to-age.
  # tatooine's public key is already a recipient in both personal.yaml and
  # work.yaml, so no virtiofs dependency on the Mac key is needed.
  home-manager.users.cabero.sops.age.keyFile =
    "${config.home-manager.users.cabero.home.homeDirectory}/.config/sops/age/keys.txt";

  environment.systemPackages = with pkgs; [
    alsa-utils
    gnumake
    pulseaudio
    pulsemixer
    jq
    wireplumber
    # Ghostty terminfo so TUIs work over `limactl shell` from a Ghostty host.
    ghostty.terminfo
  ];

  system.stateVersion = "26.05";
}
