{
  config,
  lib,
  ...
}:

let
  et = config.my.features.easytier;
  active = config.services.easytier.instances.main.enable or false;
in
{
  services.cloudflared.enable = true;

  # The upstream module creates services for JSON-credential tunnels only.
  # Read the dashboard token at runtime so it never enters the Nix store.
  systemd.services.cloudflared = lib.mkIf config.services.cloudflared.enable {
    description = "Cloudflare Tunnel (dashboard-managed)";
    # Start manually with systemctl; do not start at boot.
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];

    serviceConfig = {
      DynamicUser = true;
      LoadCredential = [ "tunnel-token:/etc/cloudflared/token" ];
      ExecStart = "${lib.getExe config.services.cloudflared.package} tunnel --no-autoupdate run --token-file %d/tunnel-token";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };

  my = {
    features.easytier.enable = lib.mkDefault true;

    remoteDesktop.headless = true;

    remoteDesktop.lamco-rdp-server = {
      enable = true;
      autoStart = active;
      address = if active then "::" else "127.0.0.1";
      port = 13998;
      openFirewall = active;
      firewallInterface = if active then et.interface else null;
    };

    remoteDesktop.wayvnc = {
      enable = true;
      address = if active then lib.head (lib.splitString "/" et.ipv4) else "127.0.0.1";
      port = 5994;
      openFirewall = active;
      firewallInterface = if active then et.interface else null;
      insecureTestMode = false;
    };
  };
}
