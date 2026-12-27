# clojure-repl-nix

Standalone `flake-parts` module for Clojure warm-REPL `numtide/devshell` commands, editor tooling packages, and built-in `clj-skill` CLI and smoke checks.

`clj-skill` is packaged directly in this flake (also exported as `packages.<system>.clj-skill` and `packages.<system>.default`) and enabled by default, so consumers do not need `agent-skills-nixpkgs` in `flake.lock`.

Development-only inputs live in `dev/flake.nix` via `flake-parts` partitions so downstream consumers never inherit formatting or test inputs in root `flake.lock`.

## Usage

Add `clojure-repl-nix` to your flake (or `dev/flake.nix` partition) and import `clojure-repl-nix.flakeModules.default` (also exported as `clojure-repl-nix.flakeModules.clojure-repl`) alongside `devshell.flakeModule`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    systems.url = "github:nix-systems/default";
    devshell = {
      url = "github:numtide/devshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    clojure-repl-nix = {
      url = "github:nhooey/clojure-repl-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        systems.follows = "systems";
      };
    };
  };

  outputs =
    { flake-parts, ... }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;
      imports = [
        inputs.devshell.flakeModule
        inputs.clojure-repl-nix.flakeModules.default
      ];

      perSystem = _: {
        devshells.default.name = "my-clojure-project";
        clojureRepl = {
          enable = true;
          aliases = "-M:test:dev";
          # Ships `clj-skill`, `repl-eval`, `repl-test`, and `checks.clj-skill` by default.
          # Set `cljSkillPackage = null;` to opt out, or pass a custom package to override.
          # Optional Kaocha JUnit XML runner (`tests-junit`):
          junit = {
            enable = true;
            projectName = "my-clojure-project";
          };
        };
      };
    };
}
```

## Options

All options live under `perSystem` → `clojureRepl`:

| Option              | Type             | Default                            | Description                                                                                                                     |
| ------------------- | ---------------- | ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `enable`            | `bool`           | `false`                            | Enable Clojure warm-REPL devshell commands and tooling.                                                                         |
| `devShellName`      | `str`            | `"default"`                        | Attribute name under `devshells` to augment with Clojure REPL commands and packages.                                            |
| `category`          | `str`            | `"repl"`                           | Devshell command category for Clojure REPL commands.                                                                            |
| `aliases`           | `str`            | `"-M:test:dev"`                    | Clojure CLI alias flag passed to `clojure`.                                                                                     |
| `middleware`        | `str`            | `"[cider.nrepl/cider-middleware]"` | nREPL middleware vector passed to `nrepl.cmdline`.                                                                              |
| `clojurePackage`    | `package`        | `pkgs.clojure`                     | Clojure CLI package used by REPL wrappers and added to the devshell.                                                            |
| `cljSkillPackage`   | `nullOr package` | built-in `clj-skill`               | `clj-skill` CLI package that enables `clj-skill`, `repl-eval`, `repl-test`, and `checks.<checkName>`; set to `null` to opt out. |
| `enableLsp`         | `bool`           | `true`                             | Include `clojure-lsp` in devshell packages.                                                                                     |
| `enableKondo`       | `bool`           | `true`                             | Include `clj-kondo` in devshell packages.                                                                                       |
| `enableCheck`       | `bool`           | `true`                             | Create an offline `clj-skill` smoke check when `cljSkillPackage` is set.                                                        |
| `checkName`         | `str`            | `"clj-skill"`                      | Attribute name created under `checks`.                                                                                          |
| `junit.enable`      | `bool`           | `false`                            | Enable the opt-in Kaocha JUnit XML test runner command (`tests-junit`) writing to `XDG_CACHE_HOME`.                             |
| `junit.aliases`     | `str`            | `"-M:test"`                        | Clojure CLI alias flag passed to `clojure` when running Kaocha with JUnit XML output.                                           |
| `junit.projectName` | `str`            | `"clojure-project"`                | Project subdirectory name under `XDG_CACHE_HOME` for default JUnit XML output.                                                  |
| `junit.category`    | `str`            | `"dev"`                            | Devshell command category for the JUnit XML test runner command.                                                                |
| `junit.commandName` | `str`            | `"tests-junit"`                    | Devshell command name for the Kaocha JUnit XML test runner.                                                                     |

## Verification

```bash
nix fmt
nix flake check
```
