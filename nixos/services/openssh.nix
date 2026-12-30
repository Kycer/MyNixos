{ config, lib, ... }:
{
  options.my.features.openssh.enable = lib.mkEnableOption "the OpenSSH server";
  config.services.openssh = lib.mkIf config.my.features.openssh.enable {
    enable = true;
    openFirewall = true;

    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
}
