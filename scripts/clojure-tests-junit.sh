#!/usr/bin/env bash
set -euo pipefail

junit_file="${CLOJURE_JUNIT_OUT:-}"
extra_args=()

while [[ $# -gt 0 ]]; do
  case "$1" in
  --out)
    if [[ $# -lt 2 ]]; then
      printf 'Missing value for --out\n' >&2
      exit 2
    fi
    junit_file="$2"
    shift 2
    ;;
  --out=*)
    junit_file="${1#--out=}"
    shift
    ;;
  -h | --help)
    cat <<'EOF'
Usage: tests-junit [--out <path>] [kaocha-args...]

Run Kaocha tests with `kaocha.plugin/junit-xml` and write JUnit XML to
`--out <path>` or `${XDG_CACHE_HOME:-$HOME/.cache}/<project>/junit/<run>/junit.xml`.
EOF
    exit 0
    ;;
  *)
    extra_args+=("$1")
    shift
    ;;
  esac
done

if [[ -z ${junit_file} ]]; then
  project="${CLOJURE_JUNIT_PROJECT:-clojure-project}"
  cache_base="${XDG_CACHE_HOME:-${HOME}/.cache}/${project}/junit"
  mkdir -p "${cache_base}"
  junit_dir="$(mktemp -d "${cache_base}/run-XXXXXX")"
  junit_file="${junit_dir}/junit.xml"
else
  mkdir -p "$(dirname "${junit_file}")"
fi

alias_args=()
if [[ -n ${CLOJURE_JUNIT_ALIASES:-} ]]; then
  read -r -a alias_args <<<"${CLOJURE_JUNIT_ALIASES}"
fi

printf 'Writing JUnit XML to %s\n' "${junit_file}"
exec clojure "${alias_args[@]}" --plugin kaocha.plugin/junit-xml --junit-xml-file "${junit_file}" "${extra_args[@]}"
