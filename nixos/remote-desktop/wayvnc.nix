{ config, lib, ... }:
let
  cfg = config.my.remoteDesktop.wayvnc;
in
{
  options.my.remoteDesktop.wayvnc.insecureTestMode =
    lib.mkEnableOption "temporary unauthenticated WayVNC exposure on all interfaces";
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = builtins.elem "wayvnc" config.my.desktop.session.capabilities;
        message = "The selected desktop does not support WayVNC.";
      }
    ];
    warnings = lib.optional cfg.insecureTestMode "WayVNC has no authentication or transport encryption.";
  };
}
