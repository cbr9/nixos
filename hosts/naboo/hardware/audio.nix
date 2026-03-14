{ pkgs, ... }:
{
  environment.systemPackages = [
    # Need pulseaudio cli tools for pipewire.
    pkgs.pulseaudio
  ];

  security.rtkit.enable = true;

  # This ensures WirePlumber starts with a clean slate every time,
  # forcing it to use your Nix rules instead of remembered GUI settings.
  systemd.user.services.wireplumber.preStart = "rm -rf %h/.local/state/wireplumber/*";

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
    wireplumber = {
      enable = true;
      extraConfig."10-audio-policy" = {
        "monitor.alsa.rules" = [
          # Blue Yeti: Pro Audio + No Auto-Profile
          {
            matches = [
              { "device.name" = "alsa_card.usb-Generic_Blue_Microphones_LT_250226133709AD0201C3_111000-00"; }
            ];
            actions = {
              update-props = {
                "device.profile" = "pro-audio";
                "api.acp.auto-profile" = false;
                "api.acp.auto-port" = false;
              };
            };
          }
          # Blue Yeti Sink/Source: Rename to "Blue Yeti"
          {
            matches = [
              {
                "node.name" =
                  "alsa_output.usb-Generic_Blue_Microphones_LT_250226133709AD0201C3_111000-00.pro-output-0";
              }
              {
                "node.name" =
                  "alsa_input.usb-Generic_Blue_Microphones_LT_250226133709AD0201C3_111000-00.pro-input-0";
              }
            ];
            actions = {
              update-props = {
                "node.description" = "Blue Yeti";
                "node.nick" = "Blue Yeti";
                "priority.session" = 2000;
                "priority.driver" = 2000;
              };
            };
          }
          # Navi 31 HDMI/DP: Pro Audio + No Auto-Profile
          {
            matches = [ { "device.name" = "alsa_card.pci-0000_2d_00.1"; } ];
            actions = {
              update-props = {
                "device.profile" = "pro-audio";
                "api.acp.auto-profile" = false;
                "api.acp.auto-port" = false;
              };
            };
          }
          # Navi 31 HDMI/DP: Rename to "Monitor"
          {
            matches = [ { "node.name" = "alsa_output.pci-0000_2d_00.1.pro-output-3"; } ];
            actions = {
              update-props = {
                "node.description" = "Monitor";
                "node.nick" = "Monitor";
                "priority.session" = 2100;
                "priority.driver" = 2100;
              };
            };
          }
          {
            matches = [
              { "node.name" = "alsa_output.pci-0000_2d_00.1.pro-output-7"; }
              { "node.name" = "alsa_output.pci-0000_2d_00.1.pro-output-8"; }
              { "node.name" = "alsa_output.pci-0000_2d_00.1.pro-output-9"; }
            ];
            actions = {
              update-props = {
                "node.disabled" = true;
              };
            };
          }
          # Starship/Matisse HD Audio Controller: Disabled
          {
            matches = [ { "device.name" = "alsa_card.pci-0000_2f_00.4"; } ];
            actions = {
              update-props = {
                "device.disabled" = true;
              };
            };
          }
          {
            matches = [
              { "device.name" = "alsa_card.usb-046d_Logitech_StreamCam_6DA3B856-02"; }
            ];
            actions = {
              update-props = {
                "device.profile" = "pro-audio";
                "api.acp.auto-profile" = false;
                "api.acp.auto-port" = false;
              };
            };
          }
        ];
      };
    };
  };
}
