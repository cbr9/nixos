{
  pkgs,
  lib,
  config,
  ...
}:
let
  hostname = config.my.host.name;
  configType = config.my.host.configType;
  flakePath = config.my.host.flakePath;
  isStandaloneHM = configType == "homeConfigurations";
in
{
  # keep this for the future
  programs.helix.languages = rec {
    language-server = {
      typescript-language-server = {
        command = "tsc";
        args = [
          "--lsp"
          "--stdio"
        ];
        config.typescript = {
          updateImportsOnFileMove.enabled = "always";
          suggest.completeFunctionCalls = true;
          tsserver.enableTracing = true;
          inlayHints.parameterNames.enabled = "all";
          inlayHints.parameterTypes.enabled = true;
          inlayHints.variableTypes.enabled = true;
          inlayHints.propertyDeclarationTypes.enabled = true;
          inlayHints.functionLikeReturnTypes = true;
          inlayHints.enumMemberValues.enabled = true;
          format.enable = false;
          format.semicolons = "remove";
          preferences.importModuleSpecifier = "non-relative";
          preferences.importModuleSpecifierEnding = "auto";
          tsserver.pluginPaths = [
            "typescript-plugin-css-modules"
            "./node_modules"
          ];
          tsserver.experimental.enableProjectDiagnostics = true;
        };
      };
      pyrefly = {
        command = "pyrefly";
        args = [ "lsp" ];
      };
      nixd = {
        command = "nixd";
        args = [ ];
        config.nixd =
          let
            flake = "(builtins.getFlake \"${flakePath}\")";
          in
          {
            nixpkgs = {
              expr = "import ${flake}.inputs.nixpkgs { }";
            };
            formatting = {
              command = [ "nixfmt" ];
            };
            options =
              if isStandaloneHM then
                {
                  home-manager.expr = "${flake}.homeConfigurations.${hostname}.options";
                }
              else
                {
                  nixos.expr = "${flake}.${configType}.${hostname}.options";
                  home-manager.expr = "${flake}.${configType}.${hostname}.options.home-manager.users.type.getSubOptions []";
                };
          };
      };
      beancount-language-server = {
        command = "beancount-language-server";
        args = [ "--stdio" ];
        config = {
          journal_file = "~/Code/ledger/main.beancount";
          formatting = {
            prefix_width = 30;
            num_width = 10;
            currency_column = 60;
            account_amount_spacing = 2;
            number_currency_spacing = 1;
          };
          diagnostic_flags = [ "!" ];
        };
      };
      rust-analyzer.config = {
        checkOnSave = true;
        cachePriming.enable = true;
        diagnostics.experimental.enable = true;
        check.features = "all";
        cargo.allFeatures = true;
        procMacro.enable = true;
        cargo.buildScripts.enable = true;
        imports.preferPrelude = true;
        serverPath = "${pkgs.lspmux}/bin/lspmux";
      };
    };

    formatter = {
      black = {
        command = "black";
        args = [
          "-"
          "-q"
        ];
      };
      nixfmt = {
        command = "nixfmt";
      };
    };

    language = [
      {
        name = "nix";
        scope = "source.nix";
        auto-format = true;
        # formatter = formatter.nixfmt;
      }
      {
        name = "typescript";
        language-servers = [ "typescript-language-server" ];
      }
      {
        name = "tsx";
        language-servers = [ "typescript-language-server" ];
      }
      {
        name = "beancount";
        auto-format = false;
      }
      {
        name = "python";
        language-servers = [
          # "pyrefly"
          "ty"
          "ruff"
        ];
        auto-format = true;
      }
    ];
  };
}
