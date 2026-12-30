{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  desktop = osConfig.my.desktop;
  enabled = desktop.session.enable && desktop.shellStyle == "noctalia";
  wallpaper = osConfig.my.theme.wallpaper;
  defaults = lib.recursiveUpdate (builtins.fromTOML (builtins.readFile ./config.toml)) (
    lib.optionalAttrs (wallpaper != null) {
      wallpaper = {
        directory = builtins.dirOf wallpaper;
        automation.enabled = true;
        default.path = wallpaper;
        last.path = wallpaper;
      };
    }
  );
  settings = lib.recursiveUpdate defaults osConfig.my.theme.noctaliaSettings;
  rawConfig = (pkgs.formats.toml { }).generate "noctalia-config.toml" settings;
  validatedConfig = pkgs.runCommand "noctalia-config.toml" { } ''
    ${lib.getExe pkgs.noctalia} config validate ${rawConfig}
    cp ${rawConfig} "$out"
  '';
in
{
  config = lib.mkIf enabled {
    home.packages =
      with pkgs;
      [
        cliphist
        wl-clipboard
      ]
      ++ lib.optional osConfig.my.features.audio.enable pkgs.pwvucontrol;

    # Components publish desktop-neutral commands. The selected desktop
    # adapter renders these into its native startup and keybinding syntax.
    my.desktop.session = {
      autostart.noctalia = [ "noctalia" ];
      commandBindings = {
        "Mod+D" = [
          "noctalia"
          "msg"
          "panel-toggle"
          "launcher"
        ];
        "Mod+B" = [
          "noctalia"
          "msg"
          "bar-toggle"
        ];
        "Mod+Alt+S" = [
          "noctalia"
          "msg"
          "settings-toggle"
        ];
        "Mod+Alt+W" = [
          "noctalia"
          "msg"
          "panel-toggle"
          "wallpaper"
        ];
        "Mod+Shift+X" = [
          "noctalia"
          "msg"
          "session"
          "lock"
        ];
        "Mod+Shift+O" = [
          "noctalia"
          "msg"
          "panel-toggle"
          "clipboard"
        ];
        "Mod+Shift+D" = [
          "noctalia"
          "msg"
          "clipboard-clear"
        ];
      };
    };

    xdg.configFile."noctalia/config.toml".source = validatedConfig;
  };
}
