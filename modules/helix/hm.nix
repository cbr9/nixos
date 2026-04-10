{
  pkgs,
  ...
}:
{
  imports = [
    ./languages.nix
    ./settings.nix
  ];

  programs.helix = {
    enable = true;
    defaultEditor = true;
    extraPackages = with pkgs; [
      clippy
      delve
      gopls
      lua-language-server
      marksman
      nixfmt
      bash-language-server
      vscode-json-languageserver
      yaml-language-server
      typescript-language-server
      ty
      typescript-go
      ruff
      shellcheck
      pyrefly
      tombi
      rust-analyzer
      lldb
      tinymist
    ];
  };
}
