#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/path-guard.sh
source "$script_dir/lib/path-guard.sh"

usage() {
  cat <<'USAGE'
Usage: path-guard.sh [options]

Options:
  --path VALUE      Inspect VALUE instead of the current PATH.
  --config FILE     Read settings from FILE.
  --fix             Print an export line for the cleaned PATH.
  --check           Exit 1 when cleanup is needed; exit 2 for strict missing dirs.
  --strict          Treat missing directories as a distinct failure in --check.
  --quiet           Suppress warnings.
  -h, --help        Show this help.
USAGE
}

config_path="$script_dir/config/path-guard.json"
target_path="${PATH-}"
mode="report"
quiet=0
strict=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --path)
      if [ "$#" -lt 2 ]; then
        printf 'missing value for --path\n' >&2
        exit 64
      fi
      target_path=$2
      shift 2
      ;;
    --config)
      if [ "$#" -lt 2 ]; then
        printf 'missing value for --config\n' >&2
        exit 64
      fi
      config_path=$2
      shift 2
      ;;
    --fix)
      mode="fix"
      shift
      ;;
    --check)
      mode="check"
      shift
      ;;
    --strict)
      strict=1
      shift
      ;;
    --quiet)
      quiet=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'unknown option: %s\n' "$1" >&2
      exit 64
      ;;
  esac
done

if [ ! -r "$config_path" ]; then
  printf 'config not readable: %s\n' "$config_path" >&2
  exit 78
fi

if ! pg_load_config "$config_path"; then
  printf 'invalid config: %s\n' "$config_path" >&2
  exit 78
fi

if [ "$PG_STRICT" -eq 1 ]; then
  strict=1
fi

if [ "$quiet" -eq 1 ]; then
  PG_QUIET=1
fi

if [ "$PG_DEDUPE" -eq 1 ]; then
  cleaned_path=$(pg_dedupe_path "$target_path")
else
  cleaned_path=$target_path
fi

missing_dirs=()
if [ "$PG_WARN_MISSING" -eq 1 ]; then
  mapfile -t missing_dirs < <(pg_missing_entries "$cleaned_path")
fi
mapfile -t duplicate_dirs < <(pg_duplicate_entries "$target_path")

if [ "$PG_WARN_MISSING" -eq 1 ] && [ "$PG_QUIET" -eq 0 ]; then
  for dir in "${missing_dirs[@]}"; do
    printf 'missing PATH directory: %s\n' "$dir" >&2
  done
fi

needs_fix=0
if [ "$cleaned_path" != "$target_path" ]; then
  needs_fix=1
fi
if [ "${#missing_dirs[@]}" -gt 0 ]; then
  needs_fix=1
fi

case "$mode" in
  fix)
    pg_render_export "$cleaned_path"
    ;;
  check)
    if [ "${#duplicate_dirs[@]}" -gt 0 ]; then
      exit 1
    fi
    if [ "${#missing_dirs[@]}" -gt 0 ]; then
      if [ "$strict" -eq 1 ]; then
        exit 2
      fi
      exit 1
    fi
    exit 0
    ;;
  report)
    if [ "$needs_fix" -eq 0 ]; then
      printf 'PATH is clean\n'
    else
      printf '%s\n' "$cleaned_path"
    fi
    ;;
esac
