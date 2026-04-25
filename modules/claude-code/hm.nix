{
  pkgs,
  config,
  lib,
  ...
}:
let
  statusline = pkgs.writeShellScriptBin "claude-statusline" ''
    input=$(cat)
    MODEL=$(echo "$input" | ${lib.getExe pkgs.jq} -r '.model.display_name')
    DIR=$(echo "$input" | ${lib.getExe pkgs.jq} -r '.workspace.current_dir')
    PCT=$(echo "$input" | ${lib.getExe pkgs.jq} -r '.context_window.used_percentage // 0' | cut -d. -f1)
    echo "[$MODEL] 📁 ''${DIR##*/} | ''${PCT}% context"
  '';
in
{
  programs.mcp = {
    enable = true;
    servers = {
      nixos = {
        command = "${pkgs.mcp-nixos}/bin/mcp-nixos";
      };
    };
  };

  programs.opencode = {
    enable = true;
    package = pkgs.master.opencode;
    enableMcpIntegration = true;
    settings = {
      permission = {
        edit = "ask";
        bash = "ask";
      };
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
      finance = ./skills/finance;
    };
  };

  programs.claude-code = {
    enable = true;
    package = pkgs.master.claude-code;
    mcpServers = config.programs.mcp.servers;
  };

  home.packages = [
    statusline
  ];
}
