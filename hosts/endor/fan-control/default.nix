{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.services.fan-control;

  python = pkgs.python3.withPackages (
    ps: with ps; [
      libgpiod
    ]
  );
  fanScript = pkgs.writeScript "fan-control-logic.py" (builtins.readFile ./main.py);
in
{
  options.services.fan-control = {
    enable = mkEnableOption "Raspberry Pi Python Fan Control";
  };

  config = mkIf cfg.enable {
    systemd.services.fan-control = {
      description = "Raspberry Pi Fan Control";
      path = with pkgs; [
        libraspberrypi
      ];
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        ExecStart = "${python}/bin/python ${fanScript}";
        Restart = "on-failure";
        # Running as root ensures hardware access without group permission issues
        User = "root";
      };
    };
  };
}
