{
  default = {
    id = 0;
    isDefault = true;
    spaces = import ./spaces.nix;
    spacesForce = false;

    settings = {
      "intl.locale.requested" = "zh-CN,en-US";
      "zen.view.use-single-toolbar" = false;
      "zen.view.show-newtab-button-top" = false;
      "zen.view.compact.enable-at-startup" = false;
      "zen.view.compact.hide-toolbar" = true;
      "zen.view.compact.toolbar-flash-popup" = true;
      "zen.library.media.enabled" = true;
      "zen.welcome-screen.seen" = true;
    };
  };
}
