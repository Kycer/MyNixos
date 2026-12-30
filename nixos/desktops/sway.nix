{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.desktop;
in
{
  config = lib.mkIf (cfg.wm == "sway") {
    my.desktop.session = {
      enable = true;
      systemdTarget = "sway-session.target";
      outputModeAdapter = pkgs.writeShellScript "sway-outputs" ''
        export PATH=${lib.makeBinPath [ pkgs.sway-unwrapped pkgs.jq ]}:$PATH
        ${builtins.readFile ./sway-outputs.sh}
      '';
      capabilities = [
        "wayvnc"
        "headless"
      ];
      loginCommand = "${config.programs.sway.package}/bin/sway";
    };

    programs.sway = {
      enable = true;
      wrapperFeatures.gtk = true;

      extraSessionCommands = ''
        export XDG_SESSION_TYPE=wayland
        export XDG_SESSION_DESKTOP=sway

        # Foot and other user services must receive the session metadata
        # before Sway's config starts the graphical session targets.
        ${pkgs.systemd}/bin/systemctl --user import-environment \
          XDG_SESSION_TYPE XDG_SESSION_DESKTOP XDG_SESSION_ID || true
      ''
      + lib.optionalString cfg.headless ''
        export WLR_BACKENDS=headless
        export WLR_LIBINPUT_NO_DEVICES=1
        export WLR_RENDERER=pixman
      '';
    };
  };
}
