{ osConfig, lib, ... }:

{
  my.niri.fragments."10-session" = ''
    prefer-no-csd

    hotkey-overlay {
        skip-at-startup
    }

    xwayland-satellite {
        path "xwayland-satellite"
    }

    environment {
        _JAVA_AWT_WM_NONREPARENTING "1"
        XCURSOR_SIZE "${toString osConfig.my.theme.cursor.size}"
        ${lib.optionalString osConfig.my.programs.fcitx5.enable ''
          XMODIFIERS "@im=fcitx"
          QT_IM_MODULE "fcitx"
          SDL_IM_MODULE "fcitx"
        ''}
        ELECTRON_OZONE_PLATFORM_HINT "auto"

        LANG ${builtins.toJSON osConfig.i18n.defaultLocale}
        ${lib.optionalString osConfig.my.programs.neovim.enable ''EDITOR "nvim"''}
    }

    screenshot-path "~/Pictures/Screenshots/Screenshot from %Y-%m-%d %H-%M-%S.png"

    animations {
    }
  '';
}
