{ config, lib, pkgs, ... }:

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
      outputModeAdapter = pkgs.writeShellScript "niri-outputs" ''
        export PATH=${lib.makeBinPath [ config.programs.niri.package pkgs.jq ]}:$PATH
        ${builtins.readFile ./niri-outputs.sh}
      '';
    };

    programs.niri = {
      enable = true;
      useNautilus = lib.mkDefault config.my.programs.nautilus.enable;
    };
  };
}
