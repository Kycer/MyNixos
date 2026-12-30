{ check, lib, ... }:
[
  (check "minimal" { } (
    c: h:
    !c.my.desktop.session.enable
    && !c.services.greetd.enable
    && !c.services.lamco-rdp-server.enable
    && !c.networking.networkmanager.enable
    && c.security.sudo.wheelNeedsPassword
    && !(lib.hasInfix "NOPASSWD" c.security.sudo.configFile)
    && !h.programs.tmux.enable
    && !h.programs.zen-browser.enable
    && !(h.programs.zsh.shellAliases ? vim)
    && !h.gtk.enable
    && !h.qt.enable
    && !h.xdg.userDirs.enable
  ))
  (check "explicit opt-ins"
    {
      my.sudo.passwordless = true;
      my.features.cloudflared = {
        enable = true;
        autoStart = true;
        tokenFile = "/run/secrets/tunnel";
      };
    }
    (
      c: _:
      !c.security.sudo.wheelNeedsPassword
      && lib.hasInfix "NOPASSWD" c.security.sudo.configFile
      && builtins.elem "multi-user.target" c.systemd.services.cloudflared.wantedBy
      &&
        c.systemd.services.cloudflared.serviceConfig.LoadCredential
        == [ "tunnel-token:/run/secrets/tunnel" ]
    )
  )
  (check "Zsh with tmux and power commands"
    {
      my.programs.tmux.enable = true;
      my.sudo.passwordlessPowerCommands = true;
      my.features.cloudflared.enable = true;
    }
    (
      c: h:
      lib.hasSuffix "/bin/zsh" h.programs.tmux.shell
      && c.security.sudo.wheelNeedsPassword
      && lib.hasInfix "systemctl suspend" c.security.sudo.configFile
      && c.systemd.services.cloudflared.wantedBy == [ ]
      &&
        c.systemd.services.cloudflared.serviceConfig.LoadCredential
        == [ "tunnel-token:/etc/cloudflared/token" ]
    )
  )
]
