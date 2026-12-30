{
  my = {
    desktop = {
      wm = "sway";
      headless = true;
      scale = 1.5;
      autoLogin = true;
      shellStyle = "custom";
      custom = {
        bar = "waybar";
        launcher = "rofi";
        notification = "swaync";
      };
    };

    features = {
      audio.enable = true;
      fonts.enable = true;
    };

    programs = {
      tmux.enable = true;
      lazygit.enable = true;
      mark-shot.enable = true;
      yazi.enable = true;
      nautilus.enable = true;
      fcitx5.enable = true;
      zen-browser.enable = true;
      git.enable = true;
      neovim.enable = true;
      networkTools.enable = true;
    };
  };
}
