# shellcheck shell=bash

pg_load_config() {
  local file=$1
  local output
  output=$(python3 - "$file" <<'PY'
import json
import sys

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as handle:
    data = json.load(handle)

if not isinstance(data, dict):
    raise SystemExit("config must be an object")

def flag(name, default):
    value = data.get(name, default)
    if not isinstance(value, bool):
        raise SystemExit(f"{name} must be a boolean")
    return "1" if value else "0"

print(
    flag("dedupe", True),
    flag("warn_missing", True),
    flag("quiet", False),
    flag("strict", False),
)
PY
) || return 1
  read -r PG_DEDUPE PG_WARN_MISSING PG_QUIET PG_STRICT <<< "$output"
}

pg_dedupe_path() {
  local input=$1
  local -a parts=()
  local -A seen=()
  local entry
  local result=""
  IFS=: read -r -a parts <<< "$input"
  for entry in "${parts[@]}"; do
    if [ -z "$entry" ]; then
      continue
    fi
    if [ -n "${seen[$entry]+x}" ]; then
      continue
    fi
    seen[$entry]=1
    if [ -z "$result" ]; then
      result=$entry
    else
      result="$result:$entry"
    fi
  done
  printf '%s\n' "$result"
}

pg_missing_entries() {
  local input=$1
  local -a parts=()
  local entry
  IFS=: read -r -a parts <<< "$input"
  for entry in "${parts[@]}"; do
    if [ -z "$entry" ]; then
      continue
    fi
    if [ ! -d "$entry" ]; then
      printf '%s\n' "$entry"
    fi
  done
}

pg_duplicate_entries() {
  local input=$1
  local -a parts=()
  local -A seen=()
  local entry
  IFS=: read -r -a parts <<< "$input"
  for entry in "${parts[@]}"; do
    if [ -z "$entry" ]; then
      continue
    fi
    if [ -n "${seen[$entry]+x}" ]; then
      printf '%s\n' "$entry"
    else
      seen[$entry]=1
    fi
  done
}

pg_render_export() {
  printf 'export PATH=%q\n' "$1"
}
