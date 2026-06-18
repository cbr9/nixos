{
  pkgs,
  config,
  lib,
  ...
}:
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

  # options.programs.helix.grammars = lib.mkOption {
  #   type = lib.types.listOf lib.types.str;
  #   default = [ ];
  #   description = "Tree-sitter grammars to include in the helix build.";
  # };

  config.programs.helix = {
    # grammars = [
    #   "nix"
    #   "bash"
    #   "kdl"
    #   "json"
    #   "yaml"
    #   "toml"
    #   "markdown"
    #   "rust"
    #   "python"
    #   "kotlin"
    #   "dockerfile"
    #   "nu"
    #   "beancount"
    #   "jjdescription"
    #   "jjrevset"
    #   "jjtemplate"
    # ];

    enable = true;
    defaultEditor = true;
    # extraPackages = [ jupyterReplSend ];
    # package = pkgs.helix.override {
    #   includeGrammarIf = gram: lib.elem gram.name config.programs.helix.grammars;
    # };
  };
}
