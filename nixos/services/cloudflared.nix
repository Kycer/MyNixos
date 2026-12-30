{ config, lib, ... }:
let
  cfg = config.my.features.cloudflared;
  package = config.services.cloudflared.package;
in
{
  options.my.features.cloudflared = {
    enable = lib.mkEnableOption "a dashboard-managed Cloudflare Tunnel";
    autoStart = lib.mkEnableOption "starting the tunnel at boot";
    tokenFile = lib.mkOption {
      type = lib.types.strMatching "/.+";
      default = "/etc/cloudflared/token";
      description = "Runtime token file outside the Nix store";
    };
  };
  config = lib.mkIf cfg.enable {
    services.cloudflared.enable = true;
    environment.systemPackages = [ package ];
    systemd.services.cloudflared = {
      description = "Cloudflare Tunnel (dashboard-managed)";
      wantedBy = lib.optional cfg.autoStart "multi-user.target";
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      serviceConfig = {
        DynamicUser = true;
        LoadCredential = [ "tunnel-token:${cfg.tokenFile}" ];
        ExecStart = "${lib.getExe package} tunnel --no-autoupdate run --token-file %d/tunnel-token";
        Restart = "on-failure";
        RestartSec = "5s";
      };
    };
  };
}
