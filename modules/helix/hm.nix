{ pkgs, ... }:
let
  jupyterReplSend =
    let
      python = pkgs.python3.withPackages (ps: [
        ps.jupyter-client
        ps.rich
      ]);
    in
    pkgs.writeShellScriptBin "jupyter-repl-send" ''
      exec ${python}/bin/python3 ${./jupyter_repl_send.py} "$@"
    '';
in
{
  imports = [
    ./languages.nix
    ./settings.nix
  ];

  programs.helix = {
    enable = true;
    defaultEditor = true;
    extraPackages = with pkgs; [
      jupyterReplSend
      clippy
      delve
      kotlin-language-server
      gopls
      lua-language-server
      beancount-language-server
      marksman
      kdlfmt
      nixfmt
      bash-language-server
      vscode-json-languageserver
      yaml-language-server
      typescript-language-server
      master.ty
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
