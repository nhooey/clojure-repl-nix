{
  devshellModule,
  flakePartsLib,
  lib,
  nixpkgs,
  pkgs,
  selfModule,
  namedModule ? selfModule,
  system,
}:
let
  mkSyntheticFlake =
    module: extraModule:
    flakePartsLib.mkFlake
      {
        inputs = {
          inherit nixpkgs;
          self = {
            outPath = ../.;
            inputs = {
              inherit nixpkgs;
            };
          };
        };
      }
      {
        systems = [ system ];
        imports = [
          devshellModule
          module
          {
            perSystem =
              { pkgs, ... }:
              {
                devshells.default = {
                  name = "synthetic-default";
                  packages = [ pkgs.hello ];
                };
              };
          }
          extraModule
        ];
      };

  stubClojurePkg = pkgs.writeShellApplication {
    name = "clojure";
    text = ''
      printf 'stub-clojure %s\n' "$*"
    '';
  };

  stubCljSkillPkg = pkgs.writeShellApplication {
    name = "clj-skill";
    text = ''
      printf 'stub-clj-skill %s\n' "$*"
    '';
  };

  baseline = mkSyntheticFlake selfModule {
    perSystem =
      { config, ... }:
      {
        legacyPackages.replCommandNames = map (c: c.name) (
          builtins.filter (c: c.category == "repl") config.devshells.default.commands
        );
      };
  };

  withNoSkill = mkSyntheticFlake selfModule {
    perSystem =
      { config, ... }:
      {
        clojureRepl = {
          enable = true;
          clojurePackage = stubClojurePkg;
        };
        legacyPackages =
          let
            replCommands = builtins.filter (c: c.category == "repl") config.devshells.default.commands;
          in
          {
            allCommandNames = map (c: c.name) config.devshells.default.commands;
            replCommandNames = map (c: c.name) replCommands;
            packageNames = map (p: p.pname or p.name) config.devshells.default.packages;
            replPackage = (lib.findFirst (c: c.name == "repl") null replCommands).package;
            replNreplPackage = (lib.findFirst (c: c.name == "repl-nrepl") null replCommands).package;
          };
      };
  };

  withSkill = mkSyntheticFlake selfModule {
    perSystem =
      { config, ... }:
      {
        clojureRepl = {
          enable = true;
          clojurePackage = stubClojurePkg;
          cljSkillPackage = stubCljSkillPkg;
          enableLsp = false;
          enableKondo = false;
        };
        legacyPackages =
          let
            replCommands = builtins.filter (c: c.category == "repl") config.devshells.default.commands;
          in
          {
            replCommandNames = map (c: c.name) replCommands;
            packageNames = map (p: p.pname or p.name) config.devshells.default.packages;
          };
      };
  };

  withCheckDisabled = mkSyntheticFlake selfModule {
    perSystem = {
      clojureRepl = {
        enable = true;
        clojurePackage = stubClojurePkg;
        cljSkillPackage = stubCljSkillPkg;
        enableCheck = false;
      };
    };
  };

  withCustomOptions = mkSyntheticFlake selfModule {
    perSystem =
      { config, ... }:
      {
        devshells.custom.name = "synthetic-custom";
        clojureRepl = {
          enable = true;
          devShellName = "custom";
          category = "clojure";
          checkName = "custom-clj-skill";
          clojurePackage = stubClojurePkg;
          cljSkillPackage = stubCljSkillPkg;
        };
        legacyPackages.customCommandNames = map (c: c.name) (
          builtins.filter (c: c.category == "clojure") config.devshells.custom.commands
        );
      };
  };

  withNamedModule = mkSyntheticFlake namedModule {
    perSystem =
      { config, ... }:
      {
        clojureRepl = {
          enable = true;
          clojurePackage = stubClojurePkg;
        };
        legacyPackages.replCommandNames = map (c: c.name) (
          builtins.filter (c: c.category == "repl") config.devshells.default.commands
        );
      };
  };
in
{
  tests = {
    testDisabledCreatesNoCheck = {
      expr = baseline.checks.${system} or { } ? clj-skill;
      expected = false;
    };

    testDisabledAddsNoReplCommands = {
      expr = baseline.legacyPackages.${system}.replCommandNames;
      expected = [ ];
    };

    testWithoutSkillCreatesNoCheck = {
      expr = withNoSkill.checks.${system} or { } ? clj-skill;
      expected = false;
    };

    testWithoutSkillExposesTwoReplCommands = {
      expr = withNoSkill.legacyPackages.${system}.replCommandNames;
      expected = [
        "repl"
        "repl-nrepl"
      ];
    };

    testWithoutSkillOmitsSkillCommands = {
      expr = {
        hasCljSkill = builtins.elem "clj-skill" withNoSkill.legacyPackages.${system}.allCommandNames;
        hasReplEval = builtins.elem "repl-eval" withNoSkill.legacyPackages.${system}.allCommandNames;
        hasReplTest = builtins.elem "repl-test" withNoSkill.legacyPackages.${system}.allCommandNames;
      };
      expected = {
        hasCljSkill = false;
        hasReplEval = false;
        hasReplTest = false;
      };
    };

    testDefaultsIncludeLspKondoAndRipgrep = {
      expr = {
        hasLsp = builtins.elem "clojure-lsp" withNoSkill.legacyPackages.${system}.packageNames;
        hasKondo = builtins.elem "clj-kondo" withNoSkill.legacyPackages.${system}.packageNames;
        hasRipgrep = builtins.elem "ripgrep" withNoSkill.legacyPackages.${system}.packageNames;
      };
      expected = {
        hasLsp = true;
        hasKondo = true;
        hasRipgrep = true;
      };
    };

    testWithSkillExposesFiveReplCommands = {
      expr = withSkill.legacyPackages.${system}.replCommandNames;
      expected = [
        "clj-skill"
        "repl"
        "repl-eval"
        "repl-nrepl"
        "repl-test"
      ];
    };

    testWithSkillCreatesCheck = {
      expr = withSkill.checks.${system} or { } ? clj-skill;
      expected = true;
    };

    testDisableLspAndKondoOmitsThem = {
      expr = {
        hasLsp = builtins.elem "clojure-lsp" withSkill.legacyPackages.${system}.packageNames;
        hasKondo = builtins.elem "clj-kondo" withSkill.legacyPackages.${system}.packageNames;
        hasRipgrep = builtins.elem "ripgrep" withSkill.legacyPackages.${system}.packageNames;
      };
      expected = {
        hasLsp = false;
        hasKondo = false;
        hasRipgrep = true;
      };
    };

    testEnableCheckFalseOmitsCheck = {
      expr = withCheckDisabled.checks.${system} or { } ? clj-skill;
      expected = false;
    };

    testCustomOptionsConfigureShellCategoryAndCheck = {
      expr = {
        hasCustomCheck = withCustomOptions.checks.${system} or { } ? custom-clj-skill;
        hasDefaultCheck = withCustomOptions.checks.${system} or { } ? clj-skill;
        commands = withCustomOptions.legacyPackages.${system}.customCommandNames;
      };
      expected = {
        hasCustomCheck = true;
        hasDefaultCheck = false;
        commands = [
          "clj-skill"
          "repl"
          "repl-eval"
          "repl-nrepl"
          "repl-test"
        ];
      };
    };

    testNamedModuleMatchesDefault = {
      expr = withNamedModule.legacyPackages.${system}.replCommandNames;
      expected = [
        "repl"
        "repl-nrepl"
      ];
    };
  };

  clojureReplSkillCheck = withSkill.checks.${system}.clj-skill;

  clojureReplWrappersCheck =
    pkgs.runCommand "clojure-repl-wrappers-smoke"
      {
        nativeBuildInputs = [
          withNoSkill.legacyPackages.${system}.replPackage
          withNoSkill.legacyPackages.${system}.replNreplPackage
        ];
      }
      ''
        bash ${../scripts/test-clojure-repl-wrappers.sh}
        touch "$out"
      '';
}
