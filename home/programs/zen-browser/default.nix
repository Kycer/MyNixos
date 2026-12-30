{
  config,
  inputs,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  zen = config.programs.zen-browser;
  profile = zen.profiles.default;
  initialSession = pkgs.writeText "zen-initial-session.json" (builtins.toJSON {
    inherit (profile.sessionStore) spaces;
    tabs = [ ];
    folders = [ ];
    groups = [ ];
    splitViewData = [ ];
  });
  initSession = pkgs.writeShellScript "zen-init-session" ''
    set -eu
    dir=$1
    file="$dir/zen-sessions.jsonlz4"
    if [[ -e $file || -L $file ]]; then exit 0; fi
    mkdir -p "$dir"
    tmp=$(mktemp "$dir/.zen-sessions.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    ${lib.getExe pkgs.mozlz4a} ${initialSession} "$tmp"
    # Publish only a complete file, without replacing a session created meanwhile.
    ln -T "$tmp" "$file" || test -f "$file"
  '';
in
{
  imports = [
    inputs.zen-browser.homeModules.beta
    ./black-white.nix
  ];

  config = lib.mkIf osConfig.my.programs.zen-browser.enable {
    programs.zen-browser = {
      enable = true;
      policies = import ./policies.nix;
      profiles = import ./profiles.nix;

      # The upstream session writer (priority 10) skips missing files.
      activationFragments.default = [
        {
          priority = 6;
          requiresLock = true;
          skipSubject = "spaces/pins";
          text = ''
            run ${initSession} ${lib.escapeShellArg "${zen.profilesPath}/${profile.path}"}
          '';
        }
      ];
    };

    # Keep mimeapps.list writable so other applications can manage their associations.
    home.sessionVariables.BROWSER = "zen-beta";
    home.activation.zenBrowserDefaults = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run env XDG_CONFIG_HOME=${lib.escapeShellArg config.xdg.configHome} \
        ${pkgs.xdg-utils}/bin/xdg-mime default zen-beta.desktop \
        text/html application/xhtml+xml x-scheme-handler/http x-scheme-handler/https
    '';
  };
}
