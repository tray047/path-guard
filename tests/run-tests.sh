#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/path-guard.sh
source "$repo_dir/lib/path-guard.sh"

failures=0
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT

check_equal() {
  local label=$1
  local expected=$2
  local actual=$3
  if [ "$actual" != "$expected" ]; then
    printf 'not ok - %s\nexpected: %s\nactual:   %s\n' "$label" "$expected" "$actual"
    failures=$((failures + 1))
  else
    printf 'ok - %s\n' "$label"
  fi
}

check_status() {
  local label=$1
  local expected=$2
  shift 2
  local status=0
  set +e
  "$repo_dir/path-guard.sh" "$@" >"$tmp_dir/out" 2>"$tmp_dir/err"
  status=$?
  set -e
  check_equal "$label" "$expected" "$status"
}

check_equal "dedupe keeps first order" "/usr/bin:/bin" "$(pg_dedupe_path "/usr/bin:/bin:/usr/bin")"
check_equal "empty segments skipped" "/usr/bin" "$(pg_dedupe_path ":/usr/bin::")"
check_equal "missing dirs listed" "/definitely/not/here" "$(pg_missing_entries "/definitely/not/here:/usr/bin")"

check_status "clean path exits zero" 0 --check --path "/usr/bin"
check_status "duplicate path exits one" 1 --check --path "/usr/bin:/usr/bin"
check_status "missing dir exits one" 1 --check --path "/usr/bin:/definitely/not/here"

fix_output=$("$repo_dir/path-guard.sh" --fix --quiet --path "/usr/bin:/usr/bin")
check_equal "fix prints export" "export PATH=/usr/bin" "$fix_output"

if [ "$failures" -ne 0 ]; then
  printf '%s test(s) failed\n' "$failures" >&2
  exit 1
fi
printf 'all tests passed\n'
