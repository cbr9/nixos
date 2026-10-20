{
  pkgs,
  ...
}:
{
  home.shellAliases = {
    "wormhole" = "wormhole-rs";
  };

  xdg.configFile."ty/ty.toml".source = (pkgs.formats.toml { }).generate "ty.toml" {
    analysis.return-type-inference = "always";
  };

  home.packages = with pkgs; [
    sops
    nixfmt
    dust
    dysk
    dua
    sox
    stable.ffmpeg
    cmake
    fd
    ouch
    ripgrep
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
    pyright
    staging.ty
    ruff
    shellcheck
    pyrefly
    dockerfile-language-server
    dockerfmt
    # tombi
    rust-analyzer
    lldb
    tinymist
    uv
  ];
}
