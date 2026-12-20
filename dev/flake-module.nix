{
  inputs,
  self,
  ...
}:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
    self.flakeModules.default
  ];

  perSystem =
    {
      lib,
      pkgs,
      system,
      ...
    }:
    let
      syntheticConsumer = import ../tests/synthetic-consumer.nix {
        devshellModule = inputs.devshell.flakeModule;
        flakePartsLib = inputs.flake-parts.lib;
        inherit lib pkgs system;
        nixpkgs = inputs.nixpkgs;
        selfModule = self.flakeModules.default;
        namedModule = self.flakeModules.clojure-repl;
      };
    in
    {
      treefmt = {
        projectRootFile = "flake.nix";
        programs = {
          nixfmt.enable = true;
          prettier = {
            enable = true;
            includes = [
              "*.md"
              "*.yaml"
              "*.yml"
            ];
          };
          shellcheck = {
            enable = true;
            excludes = [ ".envrc" ];
          };
          shfmt = {
            enable = true;
            excludes = [ ".envrc" ];
            indent_size = 2;
          };
        };
      };

      devshells.default = {
        name = "clojure-repl-nix-dev";
        motd = "clojure-repl-nix-dev — run 'menu' to list commands.";
        packages = [
          pkgs.nix-unit
        ];
      };

      checks = {
        nix-unit =
          let
            src = lib.fileset.toSource {
              root = ../.;
              fileset = lib.fileset.unions [
                ../modules
                ../pkgs
                ../scripts
                ../tests
              ];
            };
          in
          pkgs.runCommand "clojure-repl-nix-unit"
            {
              nativeBuildInputs = [ pkgs.nix-unit ];
            }
            ''
              export HOME="$TMPDIR"
              nix-unit \
                --show-trace \
                --eval-store "$TMPDIR/store" \
                --argstr clojureSkillsSrc "${inputs.clojure-skills-src}" \
                --argstr devshellSrc "${inputs.devshell}" \
                --argstr flakePartsSrc "${inputs.flake-parts}" \
                --argstr nixpkgsSrc "${inputs.nixpkgs}" \
                --argstr system "${system}" \
                ${src}/tests/unit.nix
              touch "$out"
            '';

        clj-skill-package-smoke =
          pkgs.runCommand "clj-skill-package-smoke"
            {
              nativeBuildInputs = [ self.packages.${system}.clj-skill ];
            }
            ''
              bash ${../scripts/check-clj-skill.sh}
              touch "$out"
            '';

        clojure-repl-skill-smoke = syntheticConsumer.clojureReplSkillCheck;
        clojure-repl-wrappers-smoke = syntheticConsumer.clojureReplWrappersCheck;
      };
    };
}
