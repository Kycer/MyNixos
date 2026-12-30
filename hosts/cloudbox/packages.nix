{ nurPkgs, pkgs, ... }:

{
  my.packages.home = with pkgs; [
    telegram-desktop
    nurPkgs.sqlmux
    nurPkgs.winc
  ];
}
