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
    };
  };

  programs.claude-code = {
    enable = true;
    package = pkgs.master.claude-code;
    mcpServers = config.programs.mcp.servers;
  };
}
