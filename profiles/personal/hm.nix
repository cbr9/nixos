{
  pkgs,
  lib,
  config,
  ...
}:
{
  programs.ssh.settings = {
    naboo = {
      User = config.my.user.name;
      HostName = "naboo";
      ForwardAgent = true;
    };
    endor = {
      User = config.my.user.name;
      HostName = "endor";
      ForwardAgent = true;
    };
  };

  home.packages = with pkgs; [
    beancount
    beanquery
    beancount-language-server
    stable.zotero
  ];

  programs.helix.languages = lib.mkIf config.programs.helix.enable {
    language-server.beancount-language-server = {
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

    language = [
      {
        name = "beancount";
        auto-format = false;
      }
    ];
  };
}
