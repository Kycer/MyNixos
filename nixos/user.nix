{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib) mkOption types;
  cfg = config.my.user;
  shells = {
    inherit (pkgs) fish zsh;
  };
in
{
  options.my.user = {
    name = mkOption {
      type = types.str;
      description = "Primary local user name";
    };

    extraGroups = mkOption {
      type = types.listOf types.str;
      default = [ "wheel" ];
      description = "Extra groups for the primary user";
    };

    authorizedKeys = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "SSH public keys for the primary user";
    };

    shell = mkOption {
      type = types.enum [
        "zsh"
        "fish"
      ];
      default = "zsh";
      description = "Login shell for the primary user (zsh or fish)";
    };

    git = {
      name = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Git author name";
      };

      email = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Git author email";
      };

      defaultBranch = mkOption {
        type = types.str;
        default = "main";
        description = "Default branch for new Git repositories";
      };
    };
  };
  config.programs = {
    fish.enable = cfg.shell == "fish";
    zsh.enable = cfg.shell == "zsh";
  };

  config.users.users.${cfg.name} = {
    isNormalUser = true;
    inherit (cfg) extraGroups;
    openssh.authorizedKeys.keys = cfg.authorizedKeys;
    shell = shells.${cfg.shell};
  };
}
