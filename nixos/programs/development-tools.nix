{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.my.features.developmentTools.enable =
    lib.mkEnableOption "the system C compiler and build tools";
  config.environment.systemPackages = lib.optionals config.my.features.developmentTools.enable [
    pkgs.gcc
    pkgs.gnumake
    pkgs.pkg-config
  ];
}
