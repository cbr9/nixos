{ inputs, pkgs, ... }:
{
  home.packages = [ inputs.jj-starship.packages.${pkgs.system}.jj-starship ];

  programs.starship = {
    enable = true;
    enableTransience = true;
    enableBashIntegration = false;
    enableNushellIntegration = true;
    settings = {
      hostname.ssh_only = false;
      shell.disabled = false;
      time.disabled = false;
      nix_shell.disabled = true;
      aws.disabled = true;
      git_branch.disabled = true;
      git_commit.disabled = true;
      git_state.disabled = true;
      git_metrics.disabled = true;
      git_status.disabled = true;
      custom.jj = {
        when = "jj-starship detect";
        shell = [
          "jj-starship"
          "--no-symbol"
        ];
        format = "$output ";
      };
    };
  };
}
