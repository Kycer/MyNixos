{
  lib,
  osConfig,
  pkgs,
  ...
}:
{
  config = lib.mkIf osConfig.my.programs.yazi.enable {
    home.packages = [ pkgs.yazi ];
    my.desktop.session.commandBindings."Mod+E" = lib.mkIf osConfig.my.desktop.session.enable [
      "footclient"
      "-e"
      "yazi"
    ];
  };
}
