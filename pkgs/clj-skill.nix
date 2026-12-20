# Packages the `clj-skill` Babashka CLI shipped in `chaploud/clojure-skills`
# with pinned Clojars JAR dependencies so it runs offline with no Maven fetch.
{
  pkgs,
  src,
}:
let
  inherit (pkgs) fetchMavenArtifact lib;

  # Mirror the direct dependencies declared in upstream `deps.edn` plus
  # `cljfmt`'s pure-Clojure `text-diff` transitive dependency (`tools.cli`,
  # `tools.reader`, and `rewrite-clj` are built into Babashka).
  parinferishVersion = "0.8.0";
  cljfmtVersion = "0.16.5";
  textDiffVersion = "0.1.0";

  depsEdn = builtins.readFile "${src}/deps.edn";

  clojars = [ "https://repo.clojars.org" ];

  parinferish = fetchMavenArtifact {
    groupId = "parinferish";
    artifactId = "parinferish";
    version = parinferishVersion;
    repos = clojars;
    hash = "sha256-vMEwpv0kRgnL8oVzwyjUxnO3cg01sMCYJNZFCOn6PA4=";
  };

  cljfmt = fetchMavenArtifact {
    groupId = "dev.weavejester";
    artifactId = "cljfmt";
    version = cljfmtVersion;
    repos = clojars;
    hash = "sha256-ey07EX/cHfKmRDS4B+ZVMgwP0Wpj+w/1rs3dOtgIJcc=";
  };

  textDiff = fetchMavenArtifact {
    groupId = "io.github.borkdude";
    artifactId = "text-diff";
    version = textDiffVersion;
    repos = clojars;
    hash = "sha256-RiIdsfXaY6MsqwBbWz0pTFLAOaE1YjPy0ZTzePHzhX4=";
  };

  classpath = lib.concatStringsSep ":" [
    "${src}/src"
    "${parinferish.jar}"
    "${cljfmt.jar}"
    "${textDiff.jar}"
  ];
in
assert lib.assertMsg
  (lib.hasInfix ''parinferish/parinferish {:mvn/version "${parinferishVersion}"}'' depsEdn)
  "clojure-skills-src deps.edn changed parinferish version; update pkgs/clj-skill.nix";
assert lib.assertMsg
  (lib.hasInfix ''dev.weavejester/cljfmt {:mvn/version "${cljfmtVersion}"}'' depsEdn)
  "clojure-skills-src deps.edn changed cljfmt version; update pkgs/clj-skill.nix";
pkgs.writeShellApplication {
  name = "clj-skill";
  runtimeInputs = [ pkgs.babashka ];
  text = ''exec bb --classpath "${classpath}" -m clojure-skill.main "$@"'';
}
