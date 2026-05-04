{
  pkgs,
  config,
  ...
}:
{
  programs.mcp = {
    enable = true;
    servers = {
      nixos = {
        command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
      };
      context7 = {
        url = "https://mcp.context7.com/mcp";
        headers = {
          CONTEXT7_API_KEY = "{env:CONTEXT7_API_KEY}";
        };
      };
      gh_grep = {
        url = "https://mcp.grep.app";
      };
    };
  };

  sops.secrets."context7/api-key" = {
    sopsFile = ../../secrets/personal.yaml;
  };

  home.sessionVariablesExtra = ''
    export CONTEXT7_API_KEY="$(cat ${config.sops.secrets."context7/api-key".path})"
  '';

  programs.nushell.extraEnv = ''
    $env.CONTEXT7_API_KEY = (open ${config.sops.secrets."context7/api-key".path} | str trim)
  '';

  programs.opencode = {
    enable = true;
    package = pkgs.master.opencode;
    enableMcpIntegration = true;
    settings = {
      permission = {
        edit = "ask";
        bash = "ask";
      };
      plugin = [
        # "@tarquinen/opencode-dcp@latest"
        "@mohak34/opencode-notifier@latest"
      ];
    };
    web = {
      enable = true;
      extraArgs = [
        "--hostname"
        "0.0.0.0"
        "--port"
        "28451"
      ];
    };
    skills = {
      jj-vcs = ./skills/jj-vcs;
    };
  };
}
