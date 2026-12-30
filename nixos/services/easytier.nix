{
  config,
  lib,
  options,
  ...
}:

let
  inherit (lib) mkEnableOption mkOption types;
  octet = "(0|[1-9][0-9]?|1[0-9]{2}|2[0-4][0-9]|25[0-5])";
  ipv4Cidr = types.strMatching "${octet}([.]${octet}){3}/([1-9]|[12][0-9]|3[0-2])";
  et = config.my.features.easytier;
  hasSecretFile = et.network_secret_file != null;
  hasSecret = et.network_secret != null && lib.trim et.network_secret != "";
  # Enabling the tools alone is valid. Any network override, even a single
  # performance flag, requires the complete identity and peer settings.
  networkOptions = removeAttrs options.my.features.easytier [
    "enable"
    "active"
    "address"
  ];
  hasNetworkSettings = lib.any (opt: opt.value != opt.default) (
    lib.collect lib.isOption networkOptions
  );
  missing =
    lib.optional (et.ipv4 == null) "ipv4"
    ++ lib.optional (et.network_name == null || lib.trim et.network_name == "") "network_name"
    ++ lib.optional (!hasSecret && !hasSecretFile) "network_secret 或 network_secret_file"
    ++ lib.optional (et.peers == null || et.peers == [ ]) "peers";
  active = et.enable && missing == [ ];
  listenerPorts = lib.optional (active && et.openFirewall) et.listenPort;
in
{
  options.my.features.easytier = {
    active = mkOption {
      type = types.bool;
      readOnly = true;
      description = "Whether this host runs a configured EasyTier network";
    };
    address = mkOption {
      type = types.nullOr types.str;
      readOnly = true;
      description = "EasyTier IPv4 address without CIDR when configured";
    };
    enable = mkEnableOption "EasyTier tools and optional mesh networking";
    ipv4 = mkOption {
      type = types.nullOr ipv4Cidr;
      default = null;
      example = "10.10.0.2/24";
      description = "Static virtual IPv4 address with prefix length";
    };
    network_name = mkOption {
      type = types.nullOr types.nonEmptyStr;
      default = null;
      description = "EasyTier network name";
    };
    network_secret = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Inline network secret, visible in the Nix store";
    };
    network_secret_file = mkOption {
      type = types.nullOr (types.strMatching "/.+");
      default = null;
      example = "/etc/easytier/secret";
      description = "Absolute path to a systemd environment file containing ET_NETWORK_SECRET";
    };
    peers = mkOption {
      type = types.nullOr (types.listOf (types.strMatching "[a-z][a-z0-9+.-]*://[^[:space:]]+"));
      default = null;
      example = [ "udp://example.com:11010" ];
      description = "Initial peer URIs";
    };
    interface = mkOption {
      type = types.strMatching "[a-zA-Z0-9_-]{1,15}";
      default = "easytier0";
      description = "EasyTier TUN interface name";
    };
    listenPort = mkOption {
      type = types.port;
      default = 11010;
      description = "EasyTier TCP and UDP listener port";
    };
    openFirewall = mkEnableOption "inbound EasyTier TCP and UDP connections";
    flags =
      lib.mapAttrs
        (
          name: default:
          mkOption {
            inherit default;
            type = if builtins.isBool default then types.bool else types.nonEmptyStr;
            description = "EasyTier ${name} setting";
          }
        )
        {
          enable_kcp_proxy = true;
          disable_kcp_input = false;
          latency_first = true;
          default_protocol = "udp";
          enable_encryption = true;
          disable_p2p = false;
          disable_udp_hole_punching = false;
          disable_tcp_hole_punching = false;
          enable_ipv6 = true;
          use_smoltcp = false;
        };
  };
  config = {
    my.features.easytier = {
      inherit active;
      address = if active then lib.head (lib.splitString "/" et.ipv4) else null;
    };
    assertions = [
      {
        assertion = !et.enable || !hasNetworkSettings || missing == [ ];
        message = "EasyTier 配置不完整，缺少以下参数：${lib.concatStringsSep "、" missing}";
      }
      {
        assertion = !et.enable || et.network_secret == null || !hasSecretFile;
        message = "EasyTier 的 network_secret 和 network_secret_file 只能设置一个。";
      }
      {
        assertion = !active || !lib.hasPrefix "0.0.0.0/" et.ipv4;
        message = "EasyTier ipv4 不能使用通配地址 0.0.0.0。";
      }
    ];
    networking.firewall = {
      allowedTCPPorts = listenerPorts;
      allowedUDPPorts = listenerPorts;
    };
    # The upstream module installs the CLI itself when the daemon is active.
    environment.systemPackages = lib.optional (et.enable && !active) config.services.easytier.package;

    services.easytier = lib.mkIf active {
      enable = true;
      instances.main = {
        settings = {
          inherit (et)
            ipv4
            network_name
            network_secret
            peers
            ;
          dhcp = false;
          listeners = [
            "tcp://0.0.0.0:${toString et.listenPort}"
            "udp://0.0.0.0:${toString et.listenPort}"
          ];
        };
        extraSettings.flags = et.flags // {
          dev_name = et.interface;
        };
        environmentFiles = lib.optional hasSecretFile et.network_secret_file;
        # EasyTier 2.6 logs the merged TOML (including the secret) at info level.
        extraArgs = [
          "--rpc-portal"
          "127.0.0.1:15888"
          "--console-log-level"
          "warn"
          "--disable-env-parsing"
        ];
      };
    };

    systemd.services.easytier-main = lib.mkIf (active && hasSecretFile) {
      preStart = ''
        if [[ ! "''${ET_NETWORK_SECRET:-}" =~ [^[:space:]] ]]; then
          echo "EasyTier requires a non-empty ET_NETWORK_SECRET in its environment file" >&2
          exit 1
        fi
      '';
    };
  };
}
