{
  config,
  lib,
  ...
}:

let
  inherit (lib) mkEnableOption mkOption types;
  desktopNames = map (lib.removeSuffix ".nix") (builtins.attrNames adapterFiles);
  adapterFiles = lib.filterAttrs (
    name: type: name != "default.nix" && type == "regular" && lib.hasSuffix ".nix" name
  ) (builtins.readDir ./.);
  renamedDisplayOption =
    old: name:
    lib.mkRenamedOptionModule (lib.splitString "." "my.remoteDesktop.${old}${name}") (
      lib.splitString "." "my.desktop.${name}"
    );
  desktop = config.my.desktop;
  session = desktop.session;
  noctalia = session.enable && desktop.shellStyle == "noctalia";
in
{
  # A new desktop adapter is discovered from its filename. No central import
  # list or desktop enum needs to be updated.
  imports =
    map (name: ./. + "/${name}") (builtins.attrNames adapterFiles)
    ++ map (renamedDisplayOption "") [
      "headless"
      "resolution"
    ]
    ++ map (renamedDisplayOption "wayvnc.") [
      "headless"
      "resolution"
    ];

  options.my.desktop = {
    autoLogin = mkEnableOption "starting the user's desktop through greetd without a login prompt";
    headless = mkEnableOption "a headless virtual display";
    resolution = mkOption {
      type = types.str;
      default = "1920x1080";
      description = "Resolution of the headless display";
    };
    scale = mkOption {
      type = types.addCheck types.number (value: value > 0);
      default = 1;
      description = "Scale of the headless display";
    };
    wm = mkOption {
      type = types.enum ([ "none" ] ++ desktopNames);
      default = "none";
      description = "Desktop adapter enabled on this host";
    };

    shellStyle = mkOption {
      type = types.enum [
        "noctalia"
        "custom"
      ];
      default = "noctalia";
      description = "Desktop shell style: 'noctalia' (all-in-one) or 'custom' (modular Waybar/Rofi)";
    };

    custom = {
      bar = mkOption {
        type = types.enum [
          "waybar"
          "none"
        ];
        default = "waybar";
        description = "Status bar component when shellStyle == 'custom'";
      };

      launcher = mkOption {
        type = types.enum [
          "rofi"
          "none"
        ];
        default = "rofi";
        description = "Launcher implementation when shellStyle == 'custom'";
      };

      notification = mkOption {
        type = types.enum [
          "swaync"
          "none"
        ];
        default = "swaync";
        description = "Notification daemon implementation when shellStyle == 'custom'";
      };
    };

    # Desktop adapters publish their runtime properties here. Callers use
    # this interface instead of branching on the adapter name.
    session = {
      outputModeAdapter = mkOption {
        type = types.nullOr types.package;
        default = null;
        internal = true;
        description = "Executable supporting list and set OUTPUT WIDTHxHEIGHT for active displays";
      };
      loginCommand = mkOption {
        type = types.nullOr types.str;
        default = null;
        internal = true;
        description = "Desktop command used by greetd for automatic login";
      };
      enable = mkOption {
        type = types.bool;
        default = false;
        internal = true;
        description = "Whether the selected desktop adapter provides a graphical session";
      };

      systemdTarget = mkOption {
        type = types.str;
        default = "graphical-session.target";
        internal = true;
        description = "Systemd user target owned by the selected desktop adapter";
      };

      capabilities = mkOption {
        type = types.listOf types.str;
        default = [ ];
        internal = true;
        description = "Capabilities implemented by the selected desktop adapter";
      };
    };
  };

  config = {
    assertions = [
      {
        assertion = desktop.wm == "none" || session.enable;
        message = "The selected desktop adapter did not publish an active session.";
      }
      {
        assertion = !desktop.headless || builtins.elem "headless" session.capabilities;
        message = "The selected desktop does not support my.desktop.headless.";
      }
      {
        assertion = !desktop.autoLogin || session.loginCommand != null;
        message = "The selected desktop does not support my.desktop.autoLogin.";
      }
    ];

    services.greetd = lib.mkIf (desktop.autoLogin && session.loginCommand != null) {
      enable = true;
      settings = rec {
        initial_session = {
          command = session.loginCommand;
          user = config.my.user.name;
        };
        default_session = initial_session;
      };
    };

    environment.sessionVariables.NIXOS_OZONE_WL = lib.mkIf session.enable "1";
    security.polkit.enable = lib.mkIf session.enable true;

    programs.noctalia = {
      enable = noctalia;
      # The Home Manager desktop adapter starts Noctalia with the selected
      # graphical session.
      systemd.enable = false;
      recommendedServices.enable = noctalia;
    };
  };
}
