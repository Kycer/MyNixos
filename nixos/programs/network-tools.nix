{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.my.programs.networkTools.enable = lib.mkEnableOption "network diagnostics";
  config = lib.mkIf config.my.programs.networkTools.enable {
    programs.mtr.enable = true;
    my.packages.home = with pkgs; [
      bind.dnsutils
      curl
      iperf3
      ldns
      nmap
      socat
      traceroute
      wget
      whois
    ];
  };
}
