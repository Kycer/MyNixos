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
        # Leave the pointer out of the video and let the client draw its own.
        video.cursor_mode = "hidden";
        cursor = {
          mode = "metadata";
          auto_mode = false;
        };
      };
    };

    wayvnc = {
      enable = true;
      network = "easytier";
      port = 5994;
    };
  };
}
