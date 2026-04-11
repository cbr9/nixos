{ ... }:
{
  programs.television = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    enableFishIntegration = true;

    settings = {
      tick_rate = 50;
      default_channel = "files";
      history_size = 200;
      global_history = false;

      ui = {
        use_nerd_font_icons = true;
        ui_scale = 100;
        orientation = "portrait";
        show_preview_panel = true;
        theme = "gruvbox-dark";
      };

      shell_integration.channel_triggers = {
        env = [
          "export"
          "set"
        ];
        dirs = [
          "cd"
          "ls"
          "rmdir"
        ];
        files = [
          "mv"
          "cp"
          "hx"
        ];
      };
    };
  };
}
