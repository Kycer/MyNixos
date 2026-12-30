{ config, lib, ... }:
let
  inherit (lib) mkOption types;
  et = config.my.features.easytier;
  remote = config.my.remoteDesktop;
  rdp = remote.lamco-rdp-server;
  vnc = remote.wayvnc;

  listener =
    name: port: meshAddress:
    let
      cfg = remote.${name};
      mesh = cfg.network == "easytier" && et.active;
    in
    {
      enable = lib.mkEnableOption name;
      network = mkOption {
        type = types.enum [
          "loopback"
          "easytier"
          "custom"
        ];
        default = "loopback";
        description = "Listener and firewall policy. Use custom for explicit network settings.";
      };
      port = mkOption {
        type = types.port;
        default = port;
        description = "TCP port for ${name}";
      };
      address = mkOption {
        type = types.nonEmptyStr;
        default = if mesh then meshAddress else "127.0.0.1";
        description = "Address on which ${name} listens";
      };
      openFirewall = mkOption {
        type = types.bool;
        default = mesh;
        description = "Allow incoming TCP connections for ${name}";
      };
      firewallInterface = mkOption {
        type = types.nullOr types.nonEmptyStr;
        default = if mesh then et.interface else null;
        description = "Restrict the firewall rule to one interface";
      };
    };

  isLoopback =
    address:
    builtins.match "127([.][0-9]{1,3}){3}" address != null
    || builtins.elem address [
      "::1"
      "[::1]"
      "localhost"
    ];

  # Treat dual-stack wildcard and IPv4-mapped addresses as overlapping IPv4.
  normalize =
    addr:
    if addr == "localhost" then
      "127.0.0.1"
    else
      lib.removePrefix "::ffff:" (lib.removeSuffix "]" (lib.removePrefix "[" addr));
  overlaps =
    a: b:
    let
      x = normalize a;
      y = normalize b;
    in
    x == y
    || x == "::"
    || y == "::"
    || (x == "0.0.0.0" && !lib.hasInfix ":" y)
    || (y == "0.0.0.0" && !lib.hasInfix ":" x);

  rules =
    cfg:
    lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = !et.active || et.listenPort != cfg.port;
          message = "The EasyTier listener and remote desktop cannot share port ${toString cfg.port}.";
        }
        {
          assertion = cfg.network != "loopback" || (!cfg.openFirewall && isLoopback cfg.address);
          message = "Use network = \"custom\" to configure remote access outside EasyTier.";
        }
        {
          assertion =
            cfg.network != "easytier"
            || (
              if et.active then
                cfg.firewallInterface == et.interface
              else
                !cfg.openFirewall && cfg.address == "127.0.0.1"
            );
          message = "EasyTier access must use its interface and fall back to loopback when unconfigured.";
        }
      ];
      networking.firewall = lib.mkIf cfg.openFirewall {
        allowedTCPPorts = lib.optional (cfg.firewallInterface == null) cfg.port;
        interfaces = lib.optionalAttrs (cfg.firewallInterface != null) {
          ${cfg.firewallInterface}.allowedTCPPorts = [ cfg.port ];
        };
      };
    };
in
{
  imports = [
    ./wayvnc.nix
    ./lamco-rdp-server.nix
  ];
  options.my.remoteDesktop = {
    wayvnc = listener "wayvnc" 5900 et.address;
    # Keep Lamco dual-stack and restrict access at the firewall.
    lamco-rdp-server = listener "lamco-rdp-server" 3389 "::";
  };
  config = lib.mkMerge [
    (rules vnc)
    (rules rdp)
    {
      assertions = [
        {
          assertion =
            !vnc.enable
            || !vnc.openFirewall
            || vnc.firewallInterface != null
            || vnc.insecureTestMode
            || isLoopback vnc.address;
          message = "Unauthenticated WayVNC needs a trusted firewall interface or a loopback address.";
        }
        {
          assertion = !vnc.enable || vnc.network != "easytier" || !et.active || vnc.address == et.address;
          message = "Use the EasyTier IPv4 address for WayVNC or select a custom network.";
        }
        {
          assertion = !(vnc.enable && rdp.enable && vnc.port == rdp.port && overlaps vnc.address rdp.address);
          message = "WayVNC and Lamco RDP cannot share an overlapping TCP listener.";
        }
      ];
    }
  ];
}
