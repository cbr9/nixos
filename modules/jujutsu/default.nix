{
  pkgs,
  lib,
  config,
  isDarwin,
  ...
}:
{
  home-manager.users.cabero = {
    imports = [ ./hm.nix ];

    programs.jujutsu.settings.signing = lib.mkIf config.programs._1password.enable {
      sign-all = true;
      backend = "ssh";
      key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA5Lnn2Qmi99Ynt89qRJIrmRfNBAwvVwBaBfkaSftzNB";
      backends.ssh.program =
        if isDarwin then
          "${pkgs._1password-gui}/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
        else
          "${pkgs._1password-gui}/bin/op-ssh-sign";
    };
  };
}
