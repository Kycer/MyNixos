{
  config,
  lib,
  pkgs,
  ...
}:

{
  options.my.sudo = {
    passwordless = lib.mkEnableOption "passwordless sudo for all wheel commands";
    passwordlessPowerCommands = lib.mkEnableOption "passwordless suspend, reboot and poweroff for wheel";
  };
  config.security.sudo = {
    enable = true;
    wheelNeedsPassword = !config.my.sudo.passwordless;

    extraRules =
      lib.optionals (config.my.sudo.passwordlessPowerCommands && !config.my.sudo.passwordless)
        [
          {
            groups = [ "wheel" ];
            commands =
              map
                (command: {
                  inherit command;
                  options = [ "NOPASSWD" ];
                })
                [
                  "${pkgs.systemd}/bin/systemctl suspend"
                  "${pkgs.systemd}/bin/reboot"
                  "${pkgs.systemd}/bin/poweroff"
                ];
          }
        ];
  };
}
