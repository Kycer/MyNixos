{
  config,
  inputs,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.my.remoteDesktop.lamco-rdp-server;
  et = config.my.features.easytier;
  desktop = config.my.desktop;
  adapter = desktop.session.outputModeAdapter;
  remember = cfg.rememberResolution && cfg.restartAfterDisconnect && adapter != null;
  resolution = pkgs.writeShellScript "lamco-resolution" ''
    export PATH=${pkgs.coreutils}/bin:$PATH
    exec timeout 2s ${pkgs.bash}/bin/bash ${./lamco-resolution.sh} ${adapter} ${desktop.wm} "$1"
  '';
in
{
  imports = [ inputs.nur-packages.nixosModules.lamco-rdp-server ];

  options.my.remoteDesktop.lamco-rdp-server = {
    rememberResolution = lib.mkEnableOption "saving output sizes on disconnect and restoring them before Lamco starts (requires restartAfterDisconnect and a supported desktop)";
    restartAfterDisconnect = lib.mkEnableOption "restarting Lamco after the last RDP TCP connection closes to reset virtual input";
    autoStart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Start Lamco with the graphical session when the selected network is configured";
    };
    settings = lib.mkOption {
      type = (pkgs.formats.toml { }).type;
      default = { };
      description = "Host overrides for the generated Lamco TOML file";
    };
  };
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.my.desktop.session.enable;
        message = "Lamco RDP requires a Wayland desktop session.";
      }
    ];

    systemd.user.services.lamco-rdp-server.serviceConfig.ExecStartPre = lib.mkIf remember [
      "-${resolution} restore"
    ];

    systemd.user.services.lamco-reconnect = lib.mkIf cfg.restartAfterDisconnect {
      description = "Reset Lamco virtual input after an RDP session";
      wantedBy = [ "lamco-rdp-server.service" ];
      after = [ "lamco-rdp-server.service" ];
      partOf = [ "lamco-rdp-server.service" ];
      path = [
        pkgs.systemd
        pkgs.iproute2
        pkgs.coreutils
      ];
      serviceConfig = {
        ExecStart =
          "${pkgs.bash}/bin/bash ${./lamco-reconnect.sh} ${toString cfg.port}"
          + lib.optionalString remember " ${resolution}";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };

    services.lamco-rdp-server = {
      enable = true;
      inherit (cfg) port;
      autoStart = cfg.autoStart && (cfg.network != "easytier" || et.active);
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
          cursor_mode = "metadata";
          target_fps = 30;
        };
        audio.enabled = false;
        audio_input.enabled = false;
        clipboard.enabled = true;
        input = {
          input_protocol = "auto";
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
  };
}
