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
      rememberResolution = true;
      settings = {
        input.input_protocol = "wlr";
        # PortalGeneric cannot supply cursor metadata. Show only the pointer in the video.
        video.cursor_mode = "embedded";
        cursor.mode = "painted";
      };
    };

    wayvnc = {
      enable = true;
      network = "easytier";
      port = 5994;
    };
  };
}
