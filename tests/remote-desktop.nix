{
  check,
  rejects,
  lib,
}:
let
  cloud = {
    imports = [
      ../hosts/cloudbox/desktop.nix
      ../hosts/cloudbox/networking.nix
    ];
  };
  mesh = {
    my.features.easytier = {
      ipv4 = "10.10.0.2/24";
      interface = "mesh0";
      network_name = "test";
      network_secret_file = "/etc/easytier/secret";
      peers = [ "udp://example.org:11010" ];
    };
  };
in
[
  (check "EasyTier tools only" cloud (
    c: h:
    !c.my.features.easytier.active
    && c.my.features.easytier.address == null
    && !c.services.lamco-rdp-server.autoStart
    && c.services.lamco-rdp-server.listenAddress == "127.0.0.1"
    && h.services.wayvnc.settings.address == "127.0.0.1"
    && c.networking.firewall.interfaces == { }
    && c.networking.firewall.allowedTCPPorts == [ 22 ]
  ))
  (check "cloudbox on EasyTier"
    {
      imports = [
        cloud
        mesh
      ];
    }
    (
      c: h:
      let
        fw = c.networking.firewall;
        rdp = c.services.lamco-rdp-server;
      in
      c.my.features.easytier.active
      && rdp.autoStart
      && rdp.listenAddress == "::"
      && rdp.port == 13998
      && !rdp.openFirewall
      && c.my.features.easytier.address == "10.10.0.2"
      && c.services.greetd.settings.initial_session.user == "tester"
      && h.wayland.windowManager.sway.config.output.HEADLESS-1.scale == "1.5"
      && h.wayland.windowManager.sway.config.keybindings."Mod1+Shift+s" == "exec mark-shot"
      && rdp.settings.input.input_protocol == "wlr"
      && c.systemd.user.services.lamco-reconnect.partOf == [ "lamco-rdp-server.service" ]
      && lib.hasSuffix "-sway-outputs" (toString c.my.desktop.session.outputModeAdapter)
      && lib.hasInfix "lamco-resolution" c.systemd.user.services.lamco-reconnect.serviceConfig.ExecStart
      && rdp.settings.video.cursor_mode == "embedded"
      && rdp.settings.cursor.mode == "painted"
      && !rdp.settings.cursor.auto_mode
      && c.systemd.services.easytier-main.serviceConfig.EnvironmentFile == [ "/etc/easytier/secret" ]
      && c.services.easytier.instances.main.settings.network_secret == null
      && rdp.settings.egfx.h264_bitrate == 3000
      && h.services.wayvnc.settings.address == "10.10.0.2"
      &&
        lib.sort builtins.lessThan fw.interfaces.mesh0.allowedTCPPorts == [
          5994
          13998
        ]
      && fw.interfaces.mesh0.allowedUDPPorts == [ ]
      && fw.allowedTCPPorts == [ 22 ]
    )
  )
  (check "same port on distinct addresses" {
    my.desktop.wm = "sway";
    my.remoteDesktop.wayvnc.enable = true;
    my.remoteDesktop.lamco-rdp-server = {
      enable = true;
      port = 5900;
      network = "custom";
      address = "192.0.2.1";
    };
  } (c: h: c.services.lamco-rdp-server.port == h.services.wayvnc.settings.port))
  (rejects "Unauthenticated WayVNC" {
    my.desktop.wm = "sway";
    my.remoteDesktop.wayvnc = {
      enable = true;
      network = "custom";
      openFirewall = true;
      address = "0.0.0.0";
    };
  })
  (rejects "overlapping TCP" {
    my.desktop.wm = "sway";
    my.remoteDesktop.wayvnc.enable = true;
    my.remoteDesktop.lamco-rdp-server = {
      enable = true;
      port = 5900;
      network = "custom";
      address = "::";
    };
  })
  (rejects "EasyTier listener" {
    imports = [
      cloud
      mesh
    ];
    my.features.easytier.listenPort = 13998;
  })
  (rejects "EasyTier 配置不完整" {
    my.features.easytier = {
      enable = true;
      interface = "mesh0";
    };
  })
  (rejects "Wayland desktop" { my.remoteDesktop.lamco-rdp-server.enable = true; })
]
