{
  config,
  lib,
  osConfig,
  ...
}:

let
  desktop = osConfig.my.desktop;
  enabled =
    desktop.session.enable && desktop.shellStyle == "custom" && desktop.custom.bar == "waybar";
  adapter = config.my.desktop.session.waybar;
  baseSettings = builtins.fromJSON (builtins.readFile ./config.jsonc);
  base = builtins.removeAttrs baseSettings adapter.removeModules // adapter.settings;
  settings = base // {
    modules-right = lib.filter (
      name: name != "pulseaudio" || osConfig.my.features.audio.enable
    ) base.modules-right;
    network =
      if osConfig.networking.networkmanager.enable then
        base.network
      else
        removeAttrs base.network [ "on-click" ];
    clock = base.clock // {
      timezone = osConfig.time.timeZone;
      locale = osConfig.i18n.defaultLocale;
    };
  };
in
{
  config = lib.mkIf enabled {
    programs.waybar = {
      enable = true;
      settings = [ settings ];
      style = ./style.css;
      systemd.enable = true;
      systemd.targets = [ config.wayland.systemd.target ];
    };
  };
}
