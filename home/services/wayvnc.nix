{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  cfg = osConfig.my.remoteDesktop.wayvnc;
  usesEasyTier =
    cfg.firewallInterface != null && cfg.firewallInterface == osConfig.my.features.easytier.interface;
in
{
  config = lib.mkIf cfg.enable {
    services.wayvnc = {
      enable = true;
      autoStart = true;
      systemdTarget = osConfig.my.desktop.session.systemdTarget;

      settings = {
        inherit (cfg) address port;
        enable_auth = false;
      };
    };

    systemd.user.services.wayvnc = {
      Unit.X-Restart-Triggers = [ "${config.xdg.configFile."wayvnc/config".source}" ];
      Service = {
        # User units cannot order themselves after a system service. Retry
        # until EasyTier has assigned the address on the expected interface.
        ExecStartPre = lib.mkIf usesEasyTier [
          (pkgs.writeShellScript "wayvnc-check-address" ''
            ${pkgs.iproute2}/bin/ip -4 -o address show dev ${lib.escapeShellArg cfg.firewallInterface} |
              ${pkgs.gnugrep}/bin/grep -Fq ${lib.escapeShellArg " inet ${cfg.address}/"}
          '')
        ];
        Restart = "on-failure";
        RestartSec = 3;
      };
    };
  };
}
