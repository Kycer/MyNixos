{
  config,
  lib,
  pkgs,
  ...
}:

{
  options.my.features.fonts.enable = lib.mkEnableOption "the shared font collection";
  config = lib.mkIf config.my.features.fonts.enable {
    fonts = {
      packages = with pkgs; [
        material-design-icons
        noto-fonts
        noto-fonts-cjk-sans
        noto-fonts-cjk-serif
        noto-fonts-color-emoji
        nerd-fonts.fira-code
        nerd-fonts.jetbrains-mono
        wqy_microhei
      ];

      fontconfig = {
        defaultFonts = {
          emoji = [ "Noto Color Emoji" ];
          monospace = [
            "JetBrainsMono Nerd Font Mono"
            "Noto Sans Mono CJK SC"
          ];
          sansSerif = [
            "Noto Sans CJK SC"
            "Noto Sans"
            "Noto Color Emoji"
          ];
          serif = [
            "Noto Serif CJK SC"
            "Noto Serif"
            "Noto Color Emoji"
          ];
        };

        antialias = true;

        hinting = {
          enable = true;
          autohint = true;
          style = "slight";
        };

        subpixel.rgba = "rgb";
        useEmbeddedBitmaps = false;
      };
    };
  };
}
