{
  pkgs,
  inputs,
  ...
}:
let
  pinnedPkgs = import inputs.nixpkgs-pinned { system = pkgs.stdenv.hostPlatform.system; };
in
{
  home.shellAliases = {
    "wormhole" = "wormhole-rs";
  };

  home.packages = with pkgs; [
    sops
    nixfmt
    dust
    dysk
    dua
    sox
    ffmpeg
    cmake
    fd
    ouch
    ripgrep
    magic-wormhole-rs
    sd
    mosh
    watchexec
    poppler-utils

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
    pyright
    master.ty
    typescript-go
    ruff
    shellcheck
    pyrefly
    dockerfile-language-server
    dockerfmt
    tombi
    rust-analyzer
    lldb
    tinymist
    pinnedPkgs.uv
  ];
}
