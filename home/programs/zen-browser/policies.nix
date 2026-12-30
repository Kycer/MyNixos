{
  DisableAppUpdate = true;
  DisableTelemetry = true;

  ExtensionSettings = builtins.mapAttrs (_: slug: {
    install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
    installation_mode = "force_installed";
  }) {
    "vimium-c@gdh1995.cn" = "vimium-c";
    "{fb25c100-22ce-4d5a-be7e-75f3d6f0fc13}" = "kiss-translator";
    "addon@darkreader.org" = "darkreader";
    "adguardadblocker@adguard.com" = "adguard-adblocker";
  };
}
