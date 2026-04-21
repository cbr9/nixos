{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    devenv
    jupyter
    beancount
    beanquery
  ];
}
