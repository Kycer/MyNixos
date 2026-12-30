{ inputs, mkHost }:
let
  inherit (inputs.nixpkgs) lib;
  system = "x86_64-linux";
  pkgs = inputs.nixpkgs.legacyPackages.${system};

  evaluate =
    module:
    (mkHost {
      inherit system;
      hostName = "test";
      nurPkgs = inputs.nur-packages.packages.${system};
      hostModule = {
        imports = [ module ];
        my.user.name = "tester";
        fileSystems."/" = {
          device = "/dev/test";
          fsType = "ext4";
        };
        boot.loader.grub.enable = false;
        system.stateVersion = "26.05";
      };
    }).config;

  check =
    name: module: verify:
    let
      c = evaluate module;
    in
    builtins.seq c.system.build.toplevel.drvPath (
      lib.assertMsg (verify c c.home-manager.users.tester) "Failed module check: ${name}"
    );

  rejects =
    message: module:
    lib.assertMsg (lib.any (a: !a.assertion && lib.hasInfix message a.message)
      (evaluate module).assertions
    ) "Expected an assertion containing ${message}";

  results = lib.concatMap (file: import file { inherit check rejects lib; }) [
    ./minimal.nix
    ./sway.nix
    ./niri.nix
    ./remote-desktop.nix
  ];
in
assert lib.all lib.id results;
pkgs.runCommand "my-nixos-module-checks" { } "touch $out"
