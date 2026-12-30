{
  lib,
  osConfig,
  pkgs,
  ...
}:
{
  config = lib.mkIf osConfig.my.programs.nautilus.enable {
    home.packages = [ pkgs.nautilus ];
    my.desktop.session.commandBindings."Mod+Shift+E" = lib.mkIf osConfig.my.desktop.session.enable [
      "nautilus"
    ];
  };
}
