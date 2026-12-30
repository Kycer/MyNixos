{ config, lib, ... }:
{
  options.my.features.audio.enable = lib.mkEnableOption "PipeWire audio";
  config = lib.mkIf config.my.features.audio.enable {
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      wireplumber.enable = true;
    };
  };
}
