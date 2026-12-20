{
  clojureSkillsSrc,
  devshellSrc,
  flakePartsSrc,
  nixpkgsSrc,
  system,
}:
let
  lib = import "${nixpkgsSrc}/lib";
  pkgs = import nixpkgsSrc { inherit system; };
  nixpkgsFlake = {
    _type = "flake";
    outPath = nixpkgsSrc;
    legacyPackages.${system} = pkgs;
  };
  flakeParts = (import "${flakePartsSrc}/flake.nix").outputs {
    nixpkgs-lib = {
      inherit lib;
    };
  };
  devshell = (import "${devshellSrc}/flake.nix").outputs {
    self = {
      outPath = devshellSrc;
    };
    nixpkgs = nixpkgsFlake;
  };
  selfModule = import ../modules/clojure-repl.nix {
    inherit clojureSkillsSrc;
  };
  syntheticConsumer = import ./synthetic-consumer.nix {
    devshellModule = devshell.flakeModule;
    flakePartsLib = flakeParts.lib;
    inherit
      lib
      pkgs
      system
      selfModule
      ;
    nixpkgs = nixpkgsFlake;
  };
in
syntheticConsumer.tests
