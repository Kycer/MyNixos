{
  config,
  lib,
  osConfig,
  ...
}:

let
  cfg = osConfig.my.programs.firefox;
  profiles = import ./profiles.nix { inherit config; };
  profileSections = lib.mapAttrs' (
    _: profile:
    lib.nameValuePair "Profile${toString profile.id}" (
      {
        Name = profile.name;
        IsRelative = 1;
        Path = profile.path;
      }
      // lib.optionalAttrs profile.isDefault { Default = 1; }
    )
  ) config.programs.firefox.profiles;
in
{
  config = lib.mkIf cfg.enable {
    programs.firefox = {
      enable = true;
      inherit (cfg) package;

      languagePacks = [
        "zh-CN"
      ];

      policies = import ./policies.nix;
      inherit profiles;
    };

    # Use Firefox's traditional profile manager at startup. Home Manager's
    # generated profiles.ini defaults to the last profile, so provide the
    # classic StartWithLastProfile=0 setting explicitly.
    home.file."${config.programs.firefox.configPath}/profiles.ini" = {
      force = true;
      # Home Manager also generates this file. Override that exact value;
      # home.file.force only controls replacement on disk and is not a Nix
      # module priority override.
      text = lib.mkForce (
        lib.generators.toINI { } (
          {
            General = {
              StartWithLastProfile = 0;
              Version = 2;
            };
          }
          // profileSections
        )
      );
    };
  };
}
