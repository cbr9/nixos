{
  pkgs,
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
    };
  };
}
