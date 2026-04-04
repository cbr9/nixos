{ pkgs, ... }:
{
  programs.television = {
    enable = true;
    package = pkgs.unstable.television;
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
        orientation = "landscape";
        show_preview_panel = true;
      };
    };
  };
}
