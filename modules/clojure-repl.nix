{ clojureSkillsSrc }:
{
  flake-parts-lib,
  ...
}:
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    {
      config,
      lib,
      options,
      pkgs,
      ...
    }:
    let
      cfg = config.clojureRepl;
      defaultCljSkillPackage = import ../pkgs/clj-skill.nix {
        inherit pkgs;
        src = clojureSkillsSrc;
      };
      replRuntimeInputs = [
        cfg.clojurePackage
        pkgs.git
      ];
      replRuntimeEnv = {
        CLOJURE_REPL_ALIASES = cfg.aliases;
        CLOJURE_REPL_MIDDLEWARE = cfg.middleware;
      };
      replWrapper = pkgs.writeShellApplication {
        name = "repl";
        runtimeInputs = replRuntimeInputs;
        runtimeEnv = replRuntimeEnv;
        text = builtins.readFile ../scripts/clojure-repl.sh;
      };
      replNreplWrapper = pkgs.writeShellApplication {
        name = "repl-nrepl";
        runtimeInputs = replRuntimeInputs;
        runtimeEnv = replRuntimeEnv;
        text = builtins.readFile ../scripts/clojure-repl-nrepl.sh;
      };
      junitWrapper = pkgs.writeShellApplication {
        name = cfg.junit.commandName;
        runtimeInputs = [
          cfg.clojurePackage
          pkgs.coreutils
        ];
        runtimeEnv = {
          CLOJURE_JUNIT_ALIASES = cfg.junit.aliases;
          CLOJURE_JUNIT_PROJECT = cfg.junit.projectName;
        };
        text = builtins.readFile ../scripts/clojure-tests-junit.sh;
      };
    in
    {
      options.clojureRepl = {
        enable = lib.mkEnableOption "Clojure warm-REPL devshell commands and tooling";

        devShellName = lib.mkOption {
          type = lib.types.str;
          default = "default";
          description = "Attribute name under perSystem devshells to augment with Clojure REPL commands and packages.";
        };

        category = lib.mkOption {
          type = lib.types.str;
          default = "repl";
          description = "Devshell command category for Clojure REPL commands.";
        };

        aliases = lib.mkOption {
          type = lib.types.str;
          default = "-M:test:dev";
          description = "Clojure CLI alias flag passed to clojure.";
        };

        middleware = lib.mkOption {
          type = lib.types.str;
          default = "[cider.nrepl/cider-middleware]";
          description = "nREPL middleware vector passed to nrepl.cmdline.";
        };

        clojurePackage = lib.mkOption {
          type = lib.types.package;
          default = pkgs.clojure;
          description = "Clojure CLI package used by REPL wrappers and added to the devshell.";
        };

        cljSkillPackage = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = defaultCljSkillPackage;
          defaultText = lib.literalExpression "built-in clj-skill package from clojure-repl-nix";
          description = "clj-skill CLI package used by clj-skill, repl-eval, repl-test, and checks.<checkName>. Set to null to opt out.";
        };

        enableLsp = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Include clojure-lsp in devshell packages.";
        };

        enableKondo = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Include clj-kondo in devshell packages.";
        };

        enableCheck = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Create an offline clj-skill smoke check when cljSkillPackage is set.";
        };

        checkName = lib.mkOption {
          type = lib.types.str;
          default = "clj-skill";
          description = "Attribute name created under perSystem checks.";
        };

        junit = {
          enable = lib.mkEnableOption "Kaocha JUnit XML test runner command writing to XDG_CACHE_HOME";

          aliases = lib.mkOption {
            type = lib.types.str;
            default = "-M:test";
            description = "Clojure CLI alias flag passed to clojure when running Kaocha with JUnit XML output.";
          };

          projectName = lib.mkOption {
            type = lib.types.str;
            default = "clojure-project";
            description = "Project subdirectory name under XDG_CACHE_HOME for default JUnit XML output.";
          };

          category = lib.mkOption {
            type = lib.types.str;
            default = "dev";
            description = "Devshell command category for the JUnit XML test runner command.";
          };

          commandName = lib.mkOption {
            type = lib.types.str;
            default = "tests-junit";
            description = "Devshell command name for the Kaocha JUnit XML test runner.";
          };
        };
      };

      config = lib.mkIf cfg.enable (
        lib.mkMerge [
          (lib.optionalAttrs (options ? devshells) {
            devshells.${cfg.devShellName} = {
              packages = [
                cfg.clojurePackage
              ]
              ++ lib.optional cfg.enableLsp pkgs.clojure-lsp
              ++ lib.optional cfg.enableKondo pkgs.clj-kondo
              ++ [ pkgs.ripgrep ];
              commands =
                lib.optional (cfg.cljSkillPackage != null) {
                  name = "clj-skill";
                  category = cfg.category;
                  help = "Clojure nREPL, CIDER, and static analysis CLI";
                  package = cfg.cljSkillPackage;
                }
                ++ [
                  {
                    name = "repl";
                    category = cfg.category;
                    help = "Start interactive Rebel Readline REPL with embedded nREPL server";
                    package = replWrapper;
                  }
                ]
                ++ lib.optional (cfg.cljSkillPackage != null) {
                  name = "repl-eval";
                  category = cfg.category;
                  help = "Evaluate a Clojure expression against the running nREPL server";
                  command = ''exec clj-skill repl eval "$@"'';
                }
                ++ [
                  {
                    name = "repl-nrepl";
                    category = cfg.category;
                    help = "Start headless nREPL server with CIDER middleware";
                    package = replNreplWrapper;
                  }
                ]
                ++ lib.optional (cfg.cljSkillPackage != null) {
                  name = "repl-test";
                  category = cfg.category;
                  help = "Run Clojure tests via CIDER nREPL";
                  command = ''exec clj-skill cider test "$@"'';
                }
                ++ lib.optional cfg.junit.enable {
                  name = cfg.junit.commandName;
                  category = cfg.junit.category;
                  help = "Run Kaocha tests and write JUnit XML to XDG cache";
                  package = junitWrapper;
                };
            };
          })
          (lib.mkIf (cfg.cljSkillPackage != null && cfg.enableCheck) {
            checks.${cfg.checkName} =
              pkgs.runCommand "clj-skill-check"
                {
                  nativeBuildInputs = [ cfg.cljSkillPackage ];
                }
                ''
                  bash ${../scripts/check-clj-skill.sh}
                  touch "$out"
                '';
          })
        ]
      );
    }
  );
}
