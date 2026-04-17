{
  pkgs,
  config,
  ...
}:
let
  statuslineScript = pkgs.writeShellScriptBin "claude-statusline" ''
    input=$(cat)
    MODEL=$(echo "$input" | ${pkgs.jq}/bin/jq -r '.model.display_name')
    DIR=$(echo "$input" | ${pkgs.jq}/bin/jq -r '.workspace.current_dir')
    PCT=$(echo "$input" | ${pkgs.jq}/bin/jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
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

  programs.claude-code = {
    enable = true;
    package = pkgs.master.claude-code;
    mcpServers = config.programs.mcp.servers;
    settings = {
      model = "haiku";
      alwaysThinkingEnabled = true;
      effortLevel = "medium";
      statusLine = {
        type = "command";
        command = "${statuslineScript}/bin/claude-statusline";
      };
    };
  };
}
