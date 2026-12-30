{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  profileConfig = {
    GroupOrder."0" = "Default";

    "Groups/0" = {
      Name = "Default";
      "Default Layout" = "us";
      DefaultIM = "rime";
    };

    # Keep a real keyboard input method in the group.  Without it there is
    # nothing for Fcitx to switch to when Rime is toggled off.
    "Groups/0/Items/0" = {
      Name = "keyboard-us";
      Layout = "";
    };

    "Groups/0/Items/1" = {
      Name = "rime";
      Layout = "";
    };
  };
in
{
  config = lib.mkIf osConfig.my.programs.fcitx5.enable {
    my.desktop.session.commandBindings."Mod+Ctrl+Shift+R" =
      lib.mkIf osConfig.my.desktop.session.enable
        [
          "systemctl"
          "--user"
          "restart"
          "fcitx5-daemon.service"
        ];
    i18n.inputMethod = {
      enable = true;
      type = "fcitx5";

      fcitx5 = {
        addons = [
          # Needed by GTK/XWayland applications such as Firefox. Native
          # Wayland applications still use the Wayland text-input protocol.
          pkgs.fcitx5-gtk
          pkgs.qt6Packages.fcitx5-chinese-addons
          pkgs.qt6Packages.fcitx5-configtool
          (pkgs.fcitx5-rime.override {
            rimeDataPkgs = [ pkgs.rime-ice ];
          })
          pkgs.fcitx5-nord
        ];

        waylandFrontend = true;

        settings = {
          # Ctrl+Space remains the usual Rime on/off trigger.  These explicit
          # bindings also make switching between keyboard-us and Rime work
          # even when a compositor does not expose Fcitx's tray UI.
          globalOptions.Hotkey = {
            EnumerateWithTriggerKeys = true;
            EnumerateForwardKeys = "Control+Shift_R";
            EnumerateBackwardKeys = "Control+Shift_L";
            TogglePreedit = "";
          };

          inputMethod = profileConfig;

          addons = {
            classicui.globalSection = {
              Theme = "Nord-Dark";
              DarkTheme = "Nord-Dark";
            };

            # These shortcuts are intentionally empty in the current Arch
            # configuration.
            chttrans.globalSection.Hotkey = "";

            clipboard.globalSection = {
              TriggerKey = "";
              PastePrimaryKey = "";
            };

            cloudpinyin.globalSection."Toggle Key" = "";
            keyboard.globalSection = {
              "Hint Trigger" = "";
              "One Time Hint Trigger" = "";
            };
            pinyin.globalSection = {
              SecondCandidate = "";
              ThirdCandidate = "";
            };
            punctuation.globalSection.Hotkey = "";
            quickphrase.globalSection.TriggerKey = "";
            table.globalSection = {
              ModifyDictionaryKey = "";
              ForgetWord = "";
              LookupPinyinKey = "";
            };
            unicode.globalSection = {
              TriggerKey = "";
              DirectUnicodeMode = "";
            };
          };
        };
      };
    };

    xdg.dataFile."fcitx5/rime/default.custom.yaml" = {
      force = true;
      text = ''
        patch:
          __include: rime_ice_suggestion:/
          __patch:
             menu/page_size: 8 #候选词个数
          schema_list:
            - schema: double_pinyin_flypy
      '';
    };

    xdg.dataFile."fcitx5/rime/double_pinyin_flypy.custom.yaml" = {
      force = true;
      text = ''
        patch:
          # Rime-Ice exposes this as the 简/繁 switch. Keep simplified Chinese
          # as the default even if an old user profile persisted the option.
          switches/@2/reset: 0
      '';
    };

    # One-time migration from the former Luna Pinyin setup. Rebuilding the
    # generated cache on every Home Manager activation makes activation slow
    # and needlessly discards a healthy cache.
    home.activation.rimeIceCleanup = lib.hm.dag.entryBefore [ "linkGeneration" ] ''
      rime_dir="${config.xdg.dataHome}/fcitx5/rime"
      cleanup_stamp="$rime_dir/.nixos-rime-ice-cleanup-v1"

      if [ ! -e "$cleanup_stamp" ]; then
        mkdir -p -- "$rime_dir"
        rm -f -- \
          "$rime_dir/default.yaml" \
          "$rime_dir/luna_pinyin.schema.yaml" \
          "$rime_dir/luna_pinyin.custom.yaml"
        rm -rf -- "$rime_dir/build"
        touch -- "$cleanup_stamp"
      fi
    '';
  };
}
