{ lib, ... }:

# Extend the pinned Zen module's color enum with Zen's black/white picker mode.
let
  inherit (lib.types) attrsOf enum listOf nullOr submodule;
  color = submodule {
    options.type = lib.mkOption { type = enum [ "explicit-black-white" ]; };
  };
  space = submodule {
    options.theme.colors = lib.mkOption { type = nullOr (listOf color); };
  };
  profile = submodule {
    options.spaces = lib.mkOption { type = attrsOf space; };
  };
in
{
  options.programs.zen-browser.profiles = lib.mkOption { type = attrsOf profile; };
}
