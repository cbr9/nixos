{
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    devenv
    jupyter
    kalker
    beancount
    beanquery
  ];
}
