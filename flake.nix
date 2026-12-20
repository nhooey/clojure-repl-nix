{
  description = "Standalone flake-parts module for Clojure warm-REPL devshell commands, tooling, and smoke checks";

  inputs = {
    # Rolling unstable for current Clojure CLI, clojure-lsp, and clj-kondo packages.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    systems.url = "github:nix-systems/default";
  };

  outputs =
    { flake-parts, ... }@inputs:
    let
      clojureReplModule = import ./modules/clojure-repl.nix;
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;
      imports = [
        inputs.flake-parts.flakeModules.partitions
      ];

      partitionedAttrs = {
        checks = "dev";
        devShells = "dev";
        formatter = "dev";
      };

      partitions.dev = {
        extraInputsFlake = ./dev;
        module = {
          imports = [ ./dev/flake-module.nix ];
        };
      };

      flake.flakeModules = {
        clojure-repl = clojureReplModule;
        default = clojureReplModule;
      };
    };
}
