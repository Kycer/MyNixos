{ config, lib, ... }:
{
  options.my.features.networkManager.enable = lib.mkEnableOption "NetworkManager";
  config = {
    networking.firewall.enable = lib.mkDefault true;
    networking.networkmanager.enable = lib.mkIf config.my.features.networkManager.enable true;
  };
}
