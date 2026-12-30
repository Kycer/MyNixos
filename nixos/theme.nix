{ lib, pkgs, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.my.theme = {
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
  options.my.theme.noctaliaSettings = mkOption {
    type = (pkgs.formats.toml { }).type;
    default = { };
    description = "Host-specific Noctalia settings such as monitor layout or location";
  };
  options.my.theme.wallpaper = mkOption {
    type = types.nullOr (types.strMatching "/.+");
    default = null;
    description = "Wallpaper path for Noctalia on this host";
  };
}
