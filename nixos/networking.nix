{
  config,
  lib,
  options,
  ...
}:

let
  et = config.my.features.easytier;
  hasSecretFile = et.network_secret_file != null;
  hasSecret = et.network_secret != null && lib.trim et.network_secret != "";
  # Enabling the tools alone is valid. Any network override, even a single
  # performance flag, requires the complete identity and peer settings.
  networkOptions = removeAttrs options.my.features.easytier [ "enable" ];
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
  wayvnc = config.my.remoteDesktop.wayvnc;
  wayvncIsLoopback =
    lib.hasPrefix "127." wayvnc.address
    || builtins.elem wayvnc.address [
      "::1"
      "[::1]"
      "localhost"
    ];
  exposeGlobally = wayvnc.enable && wayvnc.openFirewall && wayvnc.firewallInterface == null;
  exposeOnInterface = wayvnc.enable && wayvnc.openFirewall && wayvnc.firewallInterface != null;
in
{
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
    {
      assertion = !active || !wayvnc.enable || et.listenPort != wayvnc.port;
      message = "EasyTier listenPort 不能与 WayVNC 端口相同。";
    }
    {
      assertion =
        !wayvnc.enable
        || !wayvnc.openFirewall
        || wayvnc.firewallInterface != null
        || wayvncIsLoopback
        || wayvnc.insecureTestMode;
      message = ''
        Unauthenticated WayVNC may only be opened on loopback or a trusted
        firewall interface. Otherwise set insecureTestMode = true explicitly.
      '';
    }
  ];

  warnings = lib.optional wayvnc.insecureTestMode ''
    WayVNC is exposed without authentication or transport encryption.
    Use only for temporary testing, then bind it to a trusted address/interface.
  '';

  networking.firewall = {
    enable = true;
    allowedTCPPorts = listenerPorts ++ lib.optional exposeGlobally wayvnc.port;
    allowedUDPPorts = listenerPorts;
    interfaces = lib.optionalAttrs exposeOnInterface {
      ${wayvnc.firewallInterface}.allowedTCPPorts = [ wayvnc.port ];
    };
  };

  programs.mtr.enable = config.my.programs.networkTools.enable;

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

  services.openssh = lib.mkIf config.my.features.openssh.enable {
    enable = true;
    openFirewall = true;

    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
}
