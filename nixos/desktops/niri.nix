{ config, lib, ... }:

{
  options.my.desktop.niri.outputs = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Host-specific Niri output declarations in KDL";
  };
  config = lib.mkIf (config.my.desktop.wm == "niri") {
    my.desktop.session = {
      enable = true;
      loginCommand = "${config.programs.niri.package}/bin/niri-session";
      systemdTarget = "graphical-session.target";
    };

    programs.niri = {
      enable = true;
      useNautilus = lib.mkDefault config.my.programs.nautilus.enable;
    };
  };
}
