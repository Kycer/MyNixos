{ lib, pkgs, ... }:
let
  inherit (lib) mkEnableOption mkOption types;
in
{
  imports = [
    ./development-tools.nix
    ./network-tools.nix
    ./fonts.nix
  ];
  options.my.programs = {
    tmux.enable = mkEnableOption "tmux";
    lazygit.enable = mkEnableOption "lazygit and its tmux shortcut";
    mark-shot.enable = mkEnableOption "Mark Shot screenshots";
    nautilus.enable = mkEnableOption "Nautilus";
    yazi.enable = mkEnableOption "Yazi";
    zen-browser.enable = mkEnableOption "Zen Browser";
    fcitx5.enable = mkEnableOption "Fcitx5 user configuration";

    git.enable = mkEnableOption "Git user configuration";

    neovim = {
      enable = mkEnableOption "Neovim user configuration";
      package = mkOption {
        type = types.package;
        default = pkgs.neovim;
        defaultText = lib.literalExpression "pkgs.neovim";
        description = "Neovim package installed by Home Manager";
      };
    };
  };
}
