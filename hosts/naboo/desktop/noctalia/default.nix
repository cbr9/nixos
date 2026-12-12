{
  config,
  inputs,
  pkgs,
  ...
}:
{
  imports = [
    inputs.noctalia-greeter.nixosModules.default
    inputs.noctalia.nixosModules.default
  ];

  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;
    systemd.enable = true;
  };

  services.displayManager.noctalia-greeter = {
    enable = true;

    # Optional configuration
    greeter-args = "--session niri";
    settings = {
      cursor = {
        theme = "Bibata-Modern-Ice";
        size = 24;
        path = "${pkgs.bibata-cursors}/share/icons";
      };
      keyboard = {
        layout = "us";
      };
    };
  };

  home-manager.users.${config.my.user.name} = {
    imports = [
      inputs.noctalia.homeModules.default
    ];

    programs.noctalia = {
      systemd.enable = true;
      enable = true;
      settings = {
        bar.widgets = {
          background_opacity = 0.53;
          margin_ends = 10;
        };

        lockscreen_widgets = {
          enabled = false;
          schema_version = 2;
          widget_order = [ "lockscreen-login-box@HDMI-A-1" ];

          grid = {
            cell_size = 16;
            major_interval = 4;
            visible = true;
          };

          widget."lockscreen-login-box@HDMI-A-1" = {
            box_height = 70.0;
            box_width = 400.0;
            cx = 1376.0;
            cy = 1033.0;
            output = "HDMI-A-1";
            rotation = 0.0;
            type = "login_box";

            settings = {
              background_color = "surface_variant";
              background_opacity = 0.88;
              background_radius = 12.0;
              input_opacity = 1.0;
              input_radius = 6.0;
              show_login_button = true;
            };
          };
        };

        brightness = {
          enable_ddcutil = true;
          sync_all_monitors = false;
        };

        plugins.enabled = [ ];

        shell = {
          niri_overview_type_to_launch_enabled = true;
          panel.launcher_app_grid = true;
        };

        wallpaper = {
          fill_color = "primary";
          transition_on_startup = true;
          automation.interval_seconds = 120;
          default.path = "/home/${config.my.user.name}/Pictures/Wallpapers/redd-francisco-TOLaK1QxOWM-unsplash.jpg";
          last.path = "/home/${config.my.user.name}/Pictures/Wallpapers/redd-francisco-TOLaK1QxOWM-unsplash.jpg";
        };

        idle.behavior = {
          lock = {
            timeout = 600;
            action = "lock";
            enabled = true;
          };
          screen-off = {
            timeout = 900;
            action = "screen_off";
            enabled = true;
          };
          suspend = {
            timeout = 1800;
            action = "suspend";
            enabled = true;
          };
        };
      };
    };
  };
}
