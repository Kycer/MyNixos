{
  config,
  configRoot,
  lib,
  osConfig,
  ...
}:

{
  xdg.configFile = {
    # `just -g <recipe>` uses this file from any working directory.
    "just/justfile".source = config.lib.file.mkOutOfStoreSymlink "${configRoot}/justfile";
  };

  xdg.userDirs = lib.mkIf osConfig.my.desktop.session.enable {
    enable = true;
    createDirectories = true;
    download = "${config.home.homeDirectory}/Downloads";
    desktop = "${config.home.homeDirectory}/Desktop";
    documents = "${config.home.homeDirectory}/Documents";
    music = "${config.home.homeDirectory}/Music";
    pictures = "${config.home.homeDirectory}/Pictures";
    videos = "${config.home.homeDirectory}/Videos";
  };
}
