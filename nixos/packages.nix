{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
in
{
  options.my.packages = {
    system = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Additional packages installed system-wide on this host";
    };

    home = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "Additional packages installed for the primary user on this host";
    };
  };
  config.environment.systemPackages = config.my.packages.system ++ [
    pkgs.pciutils
    pkgs.usbutils
  ];
}
