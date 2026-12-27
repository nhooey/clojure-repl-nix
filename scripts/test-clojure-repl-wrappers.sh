#!/usr/bin/env bash
set -euo pipefail

repl_out="$(repl)"
case "$repl_out" in
*"-M:test:dev"*"nrepl.server/start-server"*) ;;
*)
  printf 'unexpected repl output: %s\n' "$repl_out" >&2
  exit 1
  ;;
esac

nrepl_out="$(repl-nrepl)"
case "$nrepl_out" in
*"-M:test:dev -m nrepl.cmdline --bind 127.0.0.1 --port 0 --middleware [cider.nrepl/cider-middleware]"*) ;;
*)
  printf 'unexpected repl-nrepl output: %s\n' "$nrepl_out" >&2
  exit 1
  ;;
esac

tmp_cache="$(mktemp -d)"
trap 'rm -rf "${tmp_cache}"' EXIT

junit_default_out="$(XDG_CACHE_HOME="${tmp_cache}" tests-junit --focus unit)"
case "$junit_default_out" in
*"Writing JUnit XML to ${tmp_cache}/sample-project/junit/run-"*"/junit.xml"*"stub-clojure -M:test --plugin kaocha.plugin/junit-xml --junit-xml-file ${tmp_cache}/sample-project/junit/run-"*"/junit.xml --focus unit"*) ;;
*)
  printf 'unexpected tests-junit default output: %s\n' "$junit_default_out" >&2
  exit 1
  ;;
esac

explicit_xml="${tmp_cache}/custom/nested/junit.xml"
junit_explicit_out="$(tests-junit --out "${explicit_xml}" --fail-fast)"
case "$junit_explicit_out" in
*"Writing JUnit XML to ${explicit_xml}"*"stub-clojure -M:test --plugin kaocha.plugin/junit-xml --junit-xml-file ${explicit_xml} --fail-fast"*) ;;
*)
  printf 'unexpected tests-junit --out output: %s\n' "$junit_explicit_out" >&2
  exit 1
  ;;
esac

if [[ ! -d "${tmp_cache}/custom/nested" ]]; then
  printf 'expected parent directory for --out to be created\n' >&2
  exit 1
fi
