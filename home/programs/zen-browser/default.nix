{
  config,
  inputs,
  lib,
  osConfig,
  pkgs,
  ...
}:

{
  imports = [ inputs.zen-browser.homeModules.beta ];

  config = lib.mkIf osConfig.my.programs.zen-browser.enable {
    programs.zen-browser = {
      enable = true;
      policies = import ./policies.nix;
      profiles = import ./profiles.nix;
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
