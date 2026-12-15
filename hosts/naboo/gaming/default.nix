{
  pkgs,
  ...
}:
let
  # Virtual EDID exposed on unused GPU port DP-1 so Sunshine can stream with
  # the physical HDMI-A-1 monitor completely powered off.
  virtualEdid = pkgs.runCommand "sunshine-virtual-edid" { } ''
    install -Dm644 ${./virtual-edid.bin} $out/lib/firmware/edid/sunshine.bin
  '';

  niriBin = "${pkgs.niri}/bin/niri";
  pactlBin = "${pkgs.pulseaudio}/bin/pactl";

  streamStart = pkgs.writeShellScript "sunshine-stream-start" ''
    set -euo pipefail

    state_file="''${XDG_RUNTIME_DIR:-/tmp}/sunshine-prev-sink"

    # Enable the virtual DP-1 output and match Moonlight's requested resolution/FPS.
    ${niriBin} msg output DP-1 on || true
    if [ -n "''${SUNSHINE_CLIENT_WIDTH:-}" ] && [ -n "''${SUNSHINE_CLIENT_HEIGHT:-}" ] && [ -n "''${SUNSHINE_CLIENT_FPS:-}" ]; then
      mode="''${SUNSHINE_CLIENT_WIDTH}x''${SUNSHINE_CLIENT_HEIGHT}@''${SUNSHINE_CLIENT_FPS}"
      ${niriBin} msg output DP-1 mode "$mode" \
        || ${niriBin} msg output DP-1 custom-mode "$mode" \
        || ${niriBin} msg output DP-1 mode "1920x1080@60" \
        || true
    fi
    ${niriBin} msg action focus-monitor DP-1 || true

    # Route audio exclusively to the PipeWire null sink so nothing plays on PC speakers.
    current_sink="$(${pactlBin} get-default-sink 2>/dev/null || true)"
    if [ -n "$current_sink" ] && [ "$current_sink" != "sunshine-sink" ]; then
      printf '%s\n' "$current_sink" > "$state_file"
    fi
    ${pactlBin} set-default-sink sunshine-sink || true
    for input_id in $(${pactlBin} list short sink-inputs 2>/dev/null | cut -f1); do
      ${pactlBin} move-sink-input "$input_id" sunshine-sink || true
    done
  '';

  streamStop = pkgs.writeShellScript "sunshine-stream-stop" ''
    set -euo pipefail

    state_file="''${XDG_RUNTIME_DIR:-/tmp}/sunshine-prev-sink"

    # Disable the virtual output so Niri returns to normal single-monitor mode.
    ${niriBin} msg output DP-1 off || true

    # Restore the previous default audio sink for normal desktop use.
    if [ -s "$state_file" ]; then
      prev_sink="$(cat "$state_file")"
      rm -f "$state_file"
      if [ -n "$prev_sink" ] && [ "$prev_sink" != "sunshine-sink" ]; then
        ${pactlBin} set-default-sink "$prev_sink" || true
        for input_id in $(${pactlBin} list short sink-inputs 2>/dev/null | cut -f1); do
          ${pactlBin} move-sink-input "$input_id" "$prev_sink" || true
        done
      fi
    fi
  '';
in
{
  programs.steam.enable = true;

  programs.gamescope.enable = true;

  # Xbox controller driver
  hardware.xpadneo.enable = true;

  # Expose a virtual display on unused connector DP-1 (kept off in Niri until streaming).
  hardware.firmware = [ virtualEdid ];
  boot.kernelParams = [
    "drm.edid_firmware=DP-1:edid/sunshine.bin"
    "video=DP-1:e"
  ];

  # Dedicated silent PipeWire null sink for Sunshine streams (low priority so
  # normal desktop audio never routes here outside a stream).
  services.pipewire.extraConfig.pipewire."99-sunshine-sink" = {
    "context.objects" = [
      {
        factory = "adapter";
        args = {
          "factory.name" = "support.null-audio-sink";
          "node.name" = "sunshine-sink";
          "node.description" = "Sunshine Virtual Audio";
          "media.class" = "Audio/Sink";
          "audio.position" = "FL,FR";
          "monitor.channel-volumes" = true;
          "monitor.passthrough" = true;
          "priority.session" = 100;
          "priority.driver" = 100;
        };
      }
    ];
  };

  # Game streaming host (Wayland/Niri KMS capture on virtual DP-1 + silent virtual audio)
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
    settings = {
      # Use Wayland wlr-screencopy + VA-API instead of KMS + Vulkan Video to
      # avoid AMD RX 7600 (RADV) display flickering on active monitors.
      capture = "wlr";
      encoder = "vaapi";
      output_name = "DP-1";
      audio_sink = "sunshine-sink";
      global_prep_cmd = builtins.toJSON [
        {
          do = "${streamStart}";
          undo = "${streamStop}";
        }
      ];
    };
  };

  # Publish Sunshine via mDNS so Moonlight auto-discovers naboo on LAN.
  services.avahi.settings.publish = {
    disable-publishing = false;
    disable-user-service-publishing = false;
    publish-addresses = true;
  };

  environment.systemPackages = [
    pkgs.moonlight-qt
  ];
}
