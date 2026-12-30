{
  lib,
  osConfig,
  pkgs,
  ...
}:

{
  home.packages =
    osConfig.my.packages.home
    ++ lib.optional osConfig.my.programs.lazygit.enable pkgs.lazygit
    ++ (with pkgs; [
      htop
      just
      p7zip
      ripgrep
      unzip
      xz
      zip
    ]);
}
