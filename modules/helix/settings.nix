{
  ...
}:
{
  # stylix.targets.helix.enable = false;
  programs.helix.settings = {
    theme = "gruvbox";
    keys = {
      select = {
        # Send selection to REPL / Jupyter kernel, skipping blank lines.
        # extend_to_line_bounds ensures a bare cursor falls back to the current line.
        "C-space" = [
          "extend_to_line_bounds"
          ":pipe-to sh -c 'rg -v \"^[[:space:]]*$\" | jupyter-repl-send'"
          "collapse_selection"
          "move_visual_line_down"
          "goto_first_nonwhitespace"
          "collapse_selection"
          "normal_mode"
        ];
      };
      normal = {
        # Send selection to REPL / Jupyter kernel, skipping blank lines
        "C-space" = [
          "extend_to_line_bounds"
          ":pipe-to sh -c 'rg -v \"^[[:space:]]*$\" | jupyter-repl-send'"
          "collapse_selection"
          "move_visual_line_down"
          "goto_first_nonwhitespace"
          "collapse_selection"
        ];
        # yazi
        space.E = [
          ":sh rm -f /tmp/unique-file"
          ":insert-output yazi '%{buffer_name}' --chooser-file=/tmp/unique-file"
          ":sh printf '\x1b[?1049h\x1b[?2004h' > /dev/tty"
          ":open %sh{cat /tmp/unique-file}"
          ":redraw"
        ];
        g = {
          l = [
            "select_mode"
            "goto_line_end"
            "normal_mode"
          ];
          h = [
            "select_mode"
            "goto_line_start"
            "normal_mode"
          ];
          g = [
            "select_mode"
            "goto_file_start"
            "normal_mode"
          ];
          G = [
            "select_mode"
            "goto_file_end"
            "normal_mode"
          ];
          e = [
            "select_mode"
            "goto_last_line"
            "normal_mode"
          ];
        };
      };
    };
    editor = {
      auto-completion = true;
      smart-tab.enable = false;
      line-number = "relative";
      true-color = true;
      cursorline = true;
      cursorcolumn = true;
      default-line-ending = "lf";
      rainbow-brackets = true;
      end-of-line-diagnostics = "hint";
      insert-final-newline = false;
      kitty-keyboard-protocol = "enabled";
      gutters = [
        "diff"
        "line-numbers"
        "spacer"
        "diagnostics"
      ];
      color-modes = true;
      bufferline = "always";
      completion-replace = false;

      cursor-shape = {
        insert = "bar";
        normal = "block";
        select = "underline";
      };

      file-picker = {
        hidden = true;
      };

      indent-guides = {
        render = true;
        # character = "⸽";
      };

      soft-wrap = {
        enable = true;
        wrap-at-text-width = false;
      };

      lsp = {
        display-inlay-hints = true;
        display-progress-messages = true;
        auto-document-highlight = true;
        goto-reference-include-declaration = false;
      };

      statusline = {
        left = [
          "mode"
          "diagnostics"
          "file-name"
        ];
        center = [
          "spinner"
        ];
        right = [
          "code-action-hint"
          "read-only-indicator"
          "version-control"
          "selections"
          "primary-selection-length"
          "total-line-numbers"
          "position"
          "file-encoding"
          "file-line-ending"
          "file-type"
        ];
        separator = "|";
        mode.normal = "NORMAL";
        mode.insert = "INSERT";
        mode.select = "SELECT";
      };

      whitespace = {
        render = {
          tab = "all";
        };
      };

      auto-save = {
        after-delay.enable = false;
        after-delay.timeout = 1000;
        focus-lost = true;
      };
    };
  };
}
