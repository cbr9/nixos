{
  config,
  lib,
  ...
}:
let
  cfg = config.my.sopsEnv;
  entries = lib.mapAttrsToList (var: secretName: {
    inherit var;
    path = config.sops.secrets.${secretName}.path;
  }) cfg;
in
{
  options.my.sopsEnv = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    description = "Mapping of environment variable names to sops secret names exported into POSIX shells, Fish, and Nushell.";
  };

  config = lib.mkIf (cfg != { }) {
    home.sessionVariablesExtra = lib.concatMapStringsSep "\n" (
      e: ''export ${e.var}="$(cat ${e.path})"''
    ) entries;

    programs.fish.shellInit = lib.mkIf config.programs.fish.enable (
      lib.concatMapStringsSep "\n" (
        e: ''test -r "${e.path}"; and set -gx ${e.var} (string trim (cat "${e.path}"))''
      ) entries
    );

    programs.nushell.extraEnv = lib.mkIf config.programs.nushell.enable (
      lib.concatMapStringsSep "\n" (e: "$env.${e.var} = (open ${e.path} | str trim)") entries
    );
  };
}
