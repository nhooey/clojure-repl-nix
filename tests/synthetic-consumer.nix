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

  withDefaults = mkSyntheticFlake selfModule {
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
            cljSkillPackageName = (lib.findFirst (c: c.name == "clj-skill") null replCommands).package.name;
            replPackage = (lib.findFirst (c: c.name == "repl") null replCommands).package;
            replNreplPackage = (lib.findFirst (c: c.name == "repl-nrepl") null replCommands).package;
          };
      };
  };

  withOptOut = mkSyntheticFlake selfModule {
    perSystem =
      { config, ... }:
      {
        clojureRepl = {
          enable = true;
          clojurePackage = stubClojurePkg;
          cljSkillPackage = null;
        };
        legacyPackages =
          let
            replCommands = builtins.filter (c: c.category == "repl") config.devshells.default.commands;
          in
          {
            allCommandNames = map (c: c.name) config.devshells.default.commands;
            replCommandNames = map (c: c.name) replCommands;
          };
      };
  };

  withCustomSkill = mkSyntheticFlake selfModule {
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

    testDefaultsIncludeBuiltInSkillCommands = {
      expr = {
        commands = withDefaults.legacyPackages.${system}.replCommandNames;
        cljSkillPackageName = withDefaults.legacyPackages.${system}.cljSkillPackageName;
        hasCheck = withDefaults.checks.${system} or { } ? clj-skill;
      };
      expected = {
        commands = [
          "clj-skill"
          "repl"
          "repl-eval"
          "repl-nrepl"
          "repl-test"
        ];
        cljSkillPackageName = "clj-skill";
        hasCheck = true;
      };
    };

    testDefaultsIncludeLspKondoAndRipgrep = {
      expr = {
        hasLsp = builtins.elem "clojure-lsp" withDefaults.legacyPackages.${system}.packageNames;
        hasKondo = builtins.elem "clj-kondo" withDefaults.legacyPackages.${system}.packageNames;
        hasRipgrep = builtins.elem "ripgrep" withDefaults.legacyPackages.${system}.packageNames;
      };
      expected = {
        hasLsp = true;
        hasKondo = true;
        hasRipgrep = true;
      };
    };

    testOptOutCreatesNoCheck = {
      expr = withOptOut.checks.${system} or { } ? clj-skill;
      expected = false;
    };

    testOptOutExposesTwoReplCommands = {
      expr = withOptOut.legacyPackages.${system}.replCommandNames;
      expected = [
        "repl"
        "repl-nrepl"
      ];
    };

    testOptOutOmitsSkillCommands = {
      expr = {
        hasCljSkill = builtins.elem "clj-skill" withOptOut.legacyPackages.${system}.allCommandNames;
        hasReplEval = builtins.elem "repl-eval" withOptOut.legacyPackages.${system}.allCommandNames;
        hasReplTest = builtins.elem "repl-test" withOptOut.legacyPackages.${system}.allCommandNames;
      };
      expected = {
        hasCljSkill = false;
        hasReplEval = false;
        hasReplTest = false;
      };
    };

    testCustomSkillExposesFiveReplCommands = {
      expr = withCustomSkill.legacyPackages.${system}.replCommandNames;
      expected = [
        "clj-skill"
        "repl"
        "repl-eval"
        "repl-nrepl"
        "repl-test"
      ];
    };

    testCustomSkillCreatesCheck = {
      expr = withCustomSkill.checks.${system} or { } ? clj-skill;
      expected = true;
    };

    testDisableLspAndKondoOmitsThem = {
      expr = {
        hasLsp = builtins.elem "clojure-lsp" withCustomSkill.legacyPackages.${system}.packageNames;
        hasKondo = builtins.elem "clj-kondo" withCustomSkill.legacyPackages.${system}.packageNames;
        hasRipgrep = builtins.elem "ripgrep" withCustomSkill.legacyPackages.${system}.packageNames;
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
        "clj-skill"
        "repl"
        "repl-eval"
        "repl-nrepl"
        "repl-test"
      ];
    };
  };

  clojureReplSkillCheck = withDefaults.checks.${system}.clj-skill;

  clojureReplWrappersCheck =
    pkgs.runCommand "clojure-repl-wrappers-smoke"
      {
        nativeBuildInputs = [
          withDefaults.legacyPackages.${system}.replPackage
          withDefaults.legacyPackages.${system}.replNreplPackage
        ];
      }
      ''
        bash ${../scripts/test-clojure-repl-wrappers.sh}
        touch "$out"
      '';
}
