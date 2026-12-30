{ lib, osConfig, ... }:
{
  config = lib.mkIf (osConfig.my.features.audio.enable && osConfig.my.desktop.session.enable) {
    my.desktop.session.lockedCommandBindings = {
      XF86AudioRaiseVolume = [
        "wpctl"
        "set-volume"
        "@DEFAULT_AUDIO_SINK@"
        "0.05+"
      ];
      XF86AudioLowerVolume = [
        "wpctl"
        "set-volume"
        "@DEFAULT_AUDIO_SINK@"
        "0.05-"
      ];
      XF86AudioMute = [
        "wpctl"
        "set-mute"
        "@DEFAULT_AUDIO_SINK@"
        "toggle"
      ];
      XF86AudioMicMute = [
        "wpctl"
        "set-mute"
        "@DEFAULT_AUDIO_SOURCE@"
        "toggle"
      ];
    };
  };
}
