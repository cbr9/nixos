{ config, ... }:
{
  services.espanso = {
    enable = true;
    matches = {
      default = {
        matches = [
          {
            trigger = ":today";
            replace = "{{today}}";
            vars = [
              {
                name = "today";
                type = "shell";
                params = {
                  cmd = "date +%Y-%m-%d";
                };
              }
            ];
          }
          {
            trigger = ":email";
            replace = config.programs.git.settings.user.email;
          }
        ];
      };
    };
  };
}
