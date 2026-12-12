{
  pkgs,
  config,
  lib,
  usePackagedHelix,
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

  # Module arguments need a default in the module system.
  config._module.args.usePackagedHelix = lib.mkDefault false;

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
    # tree-sitter-perl defines its own `bsearch`, which clashes with glibc >= 2.44's
    # C23 `_Generic` bsearch macro and fails to compile. Skip it until fixed upstream.
    # Grammars hosted on git.sr.ht (hare, wren, gemini, slisp, metamath) are fetched
    # with builtins.fetchGit at evaluation time, which fails from kamino. Skip them.
    package =
      if usePackagedHelix then
        pkgs.helix
      else
        pkgs.helix.override {
          includeGrammarIf =
            grammar: grammar.name != "perl" && !(lib.hasPrefix "https://git.sr.ht" (grammar.source.git or ""));
        };
    # extraPackages = [ jupyterReplSend ];
    # package = pkgs.helix.override {
    #   includeGrammarIf = gram: lib.elem gram.name config.programs.helix.grammars;
    # };
  };
}
