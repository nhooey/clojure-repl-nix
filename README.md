# clojure-repl-nix

Standalone `flake-parts` module for Clojure warm-REPL `numtide/devshell` commands, editor tooling packages, and optional `clj-skill` smoke checks.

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

      perSystem = { system, ... }: {
        devshells.default.name = "my-clojure-project";
        clojureRepl = {
          enable = true;
          aliases = "-M:test:dev";
          # Optional: enables `clj-skill`, `repl-eval`, `repl-test`, and `checks.clj-skill`.
          # cljSkillPackage = inputs.agent-skills-nixpkgs.packages.${system}.clj-skill;
        };
      };
    };
}
```

## Options

All options live under `perSystem` → `clojureRepl`:

| Option            | Type             | Default                            | Description                                                                                                    |
| ----------------- | ---------------- | ---------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `enable`          | `bool`           | `false`                            | Enable Clojure warm-REPL devshell commands and tooling.                                                        |
| `devShellName`    | `str`            | `"default"`                        | Attribute name under `devshells` to augment with Clojure REPL commands and packages.                           |
| `category`        | `str`            | `"repl"`                           | Devshell command category for Clojure REPL commands.                                                           |
| `aliases`         | `str`            | `"-M:test:dev"`                    | Clojure CLI alias flag passed to `clojure`.                                                                    |
| `middleware`      | `str`            | `"[cider.nrepl/cider-middleware]"` | nREPL middleware vector passed to `nrepl.cmdline`.                                                             |
| `clojurePackage`  | `package`        | `pkgs.clojure`                     | Clojure CLI package used by REPL wrappers and added to the devshell.                                           |
| `cljSkillPackage` | `nullOr package` | `null`                             | Optional `clj-skill` CLI package that enables `clj-skill`, `repl-eval`, `repl-test`, and `checks.<checkName>`. |
| `enableLsp`       | `bool`           | `true`                             | Include `clojure-lsp` in devshell packages.                                                                    |
| `enableKondo`     | `bool`           | `true`                             | Include `clj-kondo` in devshell packages.                                                                      |
| `enableCheck`     | `bool`           | `true`                             | Create an offline `clj-skill` smoke check when `cljSkillPackage` is set.                                       |
| `checkName`       | `str`            | `"clj-skill"`                      | Attribute name created under `checks`.                                                                         |

## Verification

```bash
nix fmt
nix flake check
```
