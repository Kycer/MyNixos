{
  description = "Multi-host NixOS and Home Manager configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    nur-packages = {
      url = "github:Kycer/nur-packages";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ nixpkgs, ... }:
    let
      hosts = import ./hosts;
      mkHost = import ./lib/mk-host.nix { inherit inputs; };
    in
    {
      checks.x86_64-linux.modules = import ./tests { inherit inputs mkHost; };

      nixosConfigurations = nixpkgs.lib.mapAttrs (
        hostName: host:
        mkHost {
          inherit hostName;
          inherit (host) system;
          hostModule = host.module;
          nurPkgs = inputs.nur-packages.packages.${host.system};
        }
      ) hosts;
    };
}
