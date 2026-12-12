{
  pkgs,
  config,
  ...
}:
{
  home.packages = [ pkgs.git-crypt ];
  programs.delta = {
    enable = true;
    options = {
      hyperlinks = true;
      side-by-side = true;
      line-numbers = true;
      dark = true;
    };
    enableGitIntegration = true;
    enableJujutsuIntegration = true;
  };

  programs.git = {
    enable = true;
    delta = {
    };
    lfs.enable = true;

    ignores = [
      "*~"
      "*.swp"
    ];
    settings = {
      merge.conflictstyle = "diff3";
      core = {
        editor = "hx";
        autocrlf = "input";
      };
      init.defaultBranch = "main";
      pull = {
        rebase = true;
      };
      push = {
        autoSetupRemote = true;
      };
      # url = {
      #   "ssh://git@ssh.github.com:443/" = {
      #     insteadOf = "git@github.com:";
      #   };
      #   "ssh://git@altssh.gitlab.com:443/" = {
      #     insteadOf = "git@gitlab.com:";
      #   };
      # };

      user = {
        name = config.my.user.fullName;
        email = config.my.user.email;
        signingkey = config.my.user.signingKey;
        merge.tool = "meld";
      };
    };
  };
}
