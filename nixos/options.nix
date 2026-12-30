{ lib, pkgs, ... }:

let
  inherit (lib) mkEnableOption mkOption types;
  octet = "(0|[1-9][0-9]?|1[0-9]{2}|2[0-4][0-9]|25[0-5])";
  ipv4Cidr = types.strMatching "${octet}([.]${octet}){3}/([1-9]|[12][0-9]|3[0-2])";
  desktopAdapterFiles = lib.filterAttrs (
    name: type: name != "default.nix" && type == "regular" && lib.hasSuffix ".nix" name
  ) (builtins.readDir ./desktops);
  desktopNames = map (lib.removeSuffix ".nix") (builtins.attrNames desktopAdapterFiles);
in
{
  imports = map (
    name:
    lib.mkRenamedOptionModule
      [ "my" "remoteDesktop" "wayvnc" name ]
      [ "my" "remoteDesktop" name ]
  ) [ "headless" "resolution" ];

  options.my = {
    user = {
      name = mkOption {
        type = types.str;
        description = "Primary local user name";
      };

      extraGroups = mkOption {
        type = types.listOf types.str;
        default = [ "wheel" ];
        description = "Extra groups for the primary user";
      };

      authorizedKeys = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "SSH public keys for the primary user";
      };

      shell = mkOption {
        type = types.enum [
          "zsh"
          "fish"
        ];
        default = "zsh";
        description = "Login shell for the primary user (zsh or fish)";
      };

      git = {
        name = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Git author name";
        };

        email = mkOption {
          type = types.nullOr types.str;
          default = null;
          description = "Git author email";
        };

        defaultBranch = mkOption {
          type = types.str;
          default = "main";
          description = "Default branch for new Git repositories";
        };
      };
    };

    desktop = {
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

    theme = {
      gtkTheme = {
        name = mkOption {
          type = types.str;
          default = "catppuccin-macchiato-lavender-standard";
          description = "GTK theme name";
        };
        package = mkOption {
          type = types.package;
          default = pkgs.catppuccin-gtk.override {
            accents = [ "lavender" ];
            variant = "macchiato";
          };
          description = "GTK theme package to install";
        };
      };

      iconTheme = {
        name = mkOption {
          type = types.str;
          default = "Papirus-Dark";
          description = "Icon theme name";
        };
        package = mkOption {
          type = types.package;
          default = pkgs.papirus-icon-theme;
          description = "Icon theme package to install";
        };
      };

      cursor = {
        name = mkOption {
          type = types.str;
          default = "Bibata-Modern-Classic";
          description = "Cursor theme name";
        };
        size = mkOption {
          type = types.int;
          default = 28;
          description = "Cursor theme size";
        };
        package = mkOption {
          type = types.package;
          default = pkgs.bibata-cursors;
          description = "Cursor theme package to install";
        };
      };

      font = {
        name = mkOption {
          type = types.str;
          default = "Noto Sans CJK SC";
          description = "Interface font name";
        };
        size = mkOption {
          type = types.int;
          default = 20;
          description = "Interface font size";
        };
      };
    };

    features = {
      audio.enable = mkEnableOption "PipeWire audio";
      fonts.enable = mkEnableOption "the shared font collection";
      openssh.enable = mkEnableOption "the OpenSSH server";

      easytier = {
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
    };

    flatpak = {
      enable = mkEnableOption "host-scoped Flatpak applications";

      remotes = mkOption {
        type = types.attrsOf (
          types.submodule {
            options = {
              location = mkOption {
                type = types.str;
                description = "Repository or .flatpakrepo URL used to add the remote";
              };

              url = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "Optional repository URL applied after importing the remote metadata";
              };
            };
          }
        );
        default = { };
        description = "System-wide Flatpak remotes declared by this host";
      };

      packages = mkOption {
        type = types.attrsOf (types.listOf types.str);
        default = { };
        description = "Flatpak application IDs grouped by their system remote";
      };
    };

    programs = {
      fcitx5.enable = mkEnableOption "Fcitx5 user configuration";

      firefox = {
        enable = mkEnableOption "Firefox user configuration";
        package = mkOption {
          type = types.package;
          default = pkgs.firefox;
          defaultText = lib.literalExpression "pkgs.firefox";
          description = "Firefox package installed by Home Manager";
        };
      };

      git.enable = mkEnableOption "Git user configuration";

      neovim = {
        enable = mkEnableOption "Neovim user configuration";
        package = mkOption {
          type = types.package;
          default = pkgs.neovim;
          defaultText = lib.literalExpression "pkgs.neovim";
          description = "Neovim package installed by Home Manager";
        };
      };

      networkTools.enable = mkEnableOption "user network diagnostic tools";
    };

    sudo.passwordlessPowerCommands = mkOption {
      type = types.bool;
      default = false;
      description = "Allow wheel to suspend, reboot, and power off without a password";
    };

    remoteDesktop.headless = mkEnableOption "a headless Sway session for remote desktop access";

    remoteDesktop.resolution = mkOption {
      type = types.str;
      default = "1920x1080";
      description = "Resolution of the headless Sway output";
    };

    remoteDesktop.lamco-rdp-server = {
      enable = mkEnableOption "a Lamco RDP remote desktop";

      autoStart = mkOption {
        type = types.bool;
        default = true;
        description = "Start Lamco RDP with the graphical session";
      };

      address = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Address on which Lamco RDP listens";
      };

      port = mkOption {
        type = types.port;
        default = 3389;
        description = "TCP port on which Lamco RDP listens";
      };

      openFirewall = mkEnableOption "opening the Lamco RDP TCP port";

      firewallInterface = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Limit the Lamco RDP firewall rule to one interface";
      };

      settings = mkOption {
        type = (pkgs.formats.toml { }).type;
        default = { };
        description = "Host overrides for the shared Lamco RDP settings";
      };
    };

    remoteDesktop.wayvnc = {
      enable = mkEnableOption "a WayVNC remote desktop";

      address = mkOption {
        type = types.str;
        default = "127.0.0.1";
        description = "Address on which WayVNC listens";
      };

      port = mkOption {
        type = types.port;
        default = 5900;
        description = "TCP port on which WayVNC listens";
      };

      openFirewall = mkOption {
        type = types.bool;
        default = false;
        description = "Open the configured WayVNC port in the NixOS firewall";
      };

      firewallInterface = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Limit the WayVNC firewall rule to an interface such as easytier0";
      };

      insecureTestMode = mkOption {
        type = types.bool;
        default = false;
        description = "Acknowledge unauthenticated WayVNC exposure during temporary testing";
      };
    };

    packages = {
      system = mkOption {
        type = types.listOf types.package;
        default = [ ];
        description = "Additional packages installed system-wide on this host";
      };

      home = mkOption {
        type = types.listOf types.package;
        default = [ ];
        description = "Additional packages installed for the primary user on this host";
      };
    };
  };
}
