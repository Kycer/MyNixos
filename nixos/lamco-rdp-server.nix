{
  config,
  inputs,
  lib,
  ...
}:

let
  cfg = config.my.remoteDesktop.lamco-rdp-server;
  et = config.my.features.easytier;
  active = config.services.easytier.instances.main.enable or false;
in
{
  imports = [ inputs.nur-packages.nixosModules.lamco-rdp-server ];

  config = lib.mkIf cfg.enable {
    services.lamco-rdp-server = {
      enable = true;
      inherit (cfg) autoStart port;
      listenAddress = cfg.address;
      # The NUR firewall switch opens TCP and UDP on every interface.
      openFirewall = false;
      settings = lib.recursiveUpdate {
        config_version = 2;
        server = {
          desktop_session = "on-connect";
          release_when_idle = true;
        };
        security.auth_method = "pam";
        video = {
          cursor_mode = "hidden";
          target_fps = 30;
        };
        audio.enabled = false;
        audio_input.enabled = false;
        clipboard.enabled = true;
        input = {
          input_protocol = "wlr";
          keyboard_layout = "us";
        };
        egfx = {
          enabled = true;
          codec = "avc420";
          h264_bitrate = 3000;
          qp_default = 28;
        };
        hardware_encoding = {
          enabled = true;
          quality_preset = "speed";
        };
        performance = {
          latency.mode = "interactive";
          adaptive_fps = {
            enabled = true;
            min_fps = 15;
            max_fps = 30;
          };
        };
        damage_tracking.enabled = true;
        cursor = {
          mode = "metadata";
          auto_mode = false;
          cursor_update_fps = 60;
        };
      } cfg.settings;
    };

    assertions = [
      {
        assertion = !active || et.listenPort != cfg.port;
        message = "EasyTier listenPort 不能与 Lamco RDP 端口相同。";
      }
    ];

    networking.firewall = lib.mkIf cfg.openFirewall {
      allowedTCPPorts = lib.optional (cfg.firewallInterface == null) cfg.port;
      interfaces = lib.optionalAttrs (cfg.firewallInterface != null) {
        ${cfg.firewallInterface}.allowedTCPPorts = [ cfg.port ];
      };
    };
  };
}
