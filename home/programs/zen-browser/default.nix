{
  inputs,
  lib,
  osConfig,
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

    # Limit the default associations to web content. Keep mail and text handlers.
    home.sessionVariables.BROWSER = "zen-beta";
    xdg.mimeApps = {
      enable = true;
      defaultApplications = lib.genAttrs [
        "text/html"
        "application/xhtml+xml"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
      ] (_: [ "zen-beta.desktop" ]);
    };
  };
}
