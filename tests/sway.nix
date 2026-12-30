{ check, lib, ... }:
[
  (check "local Sway with WayVNC"
    {
      my.desktop = {
        wm = "sway";
        shellStyle = "custom";
      };
      my.remoteDesktop.wayvnc.enable = true;
      my.programs.zen-browser.enable = true;
    }
    (
      c: h:
      let
        keys = h.wayland.windowManager.sway.config.keybindings;
        zen = h.programs.zen-browser;
        profile = zen.profiles.default;
      in
      h.services.wayvnc.enable
      && zen.enable
      && builtins.length (builtins.attrNames zen.policies.ExtensionSettings) == 4
      && builtins.attrNames profile.spaces == [ "Daily" "Dev" "Lab" ]
      && map (space: space.name) profile.sessionStore.spaces == [ "Daily" "Dev" "Lab" ]
      && lib.hasInfix "zen-init-session" h.home.activation.zen-browser-default.data
      && !profile.spacesForce
      && !(h.xdg.configFile ? "mimeapps.list")
      && lib.hasInfix "xdg-mime default zen-beta.desktop" h.home.activation.zenBrowserDefaults.data
      && lib.hasInfix "x-scheme-handler/https" h.home.activation.zenBrowserDefaults.data
      && !c.services.greetd.enable
      && h.services.wayvnc.settings.address == "127.0.0.1"
      && keys."Mod1+Return" == "exec footclient"
      && !(keys ? "Mod1+e")
      && !(keys ? "Mod1+Shift+s")
      && !(keys ? "Mod1+Ctrl+Shift+r")
      && !(keys ? "--locked XF86AudioMute")
    )
  )
  (check "headless RDP without VNC"
    {
      my.desktop = {
        wm = "sway";
        headless = true;
        autoLogin = true;
      };
      my.remoteDesktop.lamco-rdp-server.enable = true;
      my.user.shell = "fish";
      my.programs = {
        tmux.enable = true;
        yazi.enable = true;
        fcitx5.enable = true;
      };
      my.features.audio.enable = true;
    }
    (
      c: h:
      let
        sway = h.wayland.windowManager.sway.config;
      in
      c.services.greetd.enable
      && !h.services.wayvnc.enable
      && c.services.lamco-rdp-server.autoStart
      && c.services.lamco-rdp-server.listenAddress == "127.0.0.1"
      && sway.output.HEADLESS-1.mode == "1920x1080"
      && sway.keybindings."Mod1+e" == "exec footclient -e yazi"
      && sway.keybindings ? "--locked XF86AudioMute"
      && sway.keybindings ? "Mod1+Ctrl+Shift+r"
      && lib.hasSuffix "/bin/fish" h.programs.tmux.shell
    )
  )
]
