{ lib, osConfig, ... }:
let
  outputs = osConfig.my.desktop.niri.outputs;
in
{
  my.niri.fragments."20-outputs" = lib.mkIf (outputs != "") outputs;
}
