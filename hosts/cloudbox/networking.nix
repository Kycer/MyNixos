{ lib, ... }:
{
  my.features = {
    networkManager.enable = true;
    openssh.enable = true;
    easytier.enable = lib.mkDefault true;
    cloudflared.enable = true;
  };

  my.remoteDesktop = {
    lamco-rdp-server = {
      enable = true;
      network = "easytier";
      port = 13998;
      restartAfterDisconnect = true;
      settings.input.input_protocol = "wlr";
    };

    wayvnc = {
      enable = true;
      network = "easytier";
      port = 5994;
    };
  };
}
