{
  check,
  rejects,
  lib,
}:
[
  (check "Niri with host outputs and custom RDP"
    {
      my.desktop.wm = "niri";
      my.desktop.autoLogin = true;
      my.desktop.niri.outputs = ''output "DP-2" { scale 2; }'';
      my.programs.nautilus.enable = true;
      my.remoteDesktop.lamco-rdp-server = {
        enable = true;
        restartAfterDisconnect = true;
        rememberResolution = true;
        network = "custom";
        address = "192.0.2.1";
        openFirewall = true;
        firewallInterface = "lan0";
      };
    }
    (
      c: h:
      let
        fragments = h.my.niri.fragments;
      in
      lib.hasSuffix "/bin/niri-session" c.services.greetd.settings.initial_session.command
      && lib.hasInfix "DP-2" fragments."20-outputs"
      && lib.hasInfix "nautilus" fragments."70-binds"
      && !(lib.hasInfix "fcitx" fragments."10-session")
      && !(lib.hasInfix "nvim" fragments."10-session")
      && c.services.lamco-rdp-server.settings.input.input_protocol == "auto"
      && lib.hasSuffix "-niri-outputs" (toString c.my.desktop.session.outputModeAdapter)
      && lib.hasInfix "lamco-resolution" c.systemd.user.services.lamco-reconnect.serviceConfig.ExecStart
      && c.networking.firewall.interfaces.lan0.allowedTCPPorts == [ 3389 ]
    )
  )
  (rejects "my.desktop.headless" {
    my.desktop = {
      wm = "niri";
      headless = true;
    };
  })
  (rejects "WayVNC" {
    my.desktop.wm = "niri";
    my.remoteDesktop.wayvnc.enable = true;
  })
]
