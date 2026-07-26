# path-guard

PATH Guard keeps shell startup from growing a duplicate-filled PATH. It also
reports directories that are listed but no longer exist. The intended entry
point is a small `.profile` snippet, not a long-running daemon.

## What it does

- Removes duplicate entries while preserving first-seen order.
- Leaves the original PATH untouched unless `--fix` is requested.
- Warns on missing directories by default; `--quiet` suppresses warnings.
- Reads defaults from `config/path-guard.json`.
- Supports `--check` for startup scripts that only need a status code.

## Edge cases

- Empty path segments are skipped instead of being treated as the current dir.
- Spaces in directory names are preserved.
- A missing config file is an error; malformed JSON exits with status 78.
- `--check` returns 1 when cleanup or missing-directory warnings are present.
- `--strict` makes missing directories return 2 instead of 1.

## Usage

Report the cleaned PATH and any missing directories:

```sh
./path-guard.sh --path "/usr/bin:/bin:/usr/bin:/opt/gone"
```

Print an export line for `.profile`:

```sh
eval "$(./path-guard.sh --fix --quiet)"
```

Run the test suite:

```sh
./tests/run-tests.sh
```

## Limitations

The script treats each colon-separated value as a literal path. It does not
expand `~`, resolve symlinks, or rewrite the parent shell's PATH by itself.
Use `--fix` with `eval` when you want the current shell updated. The JSON
config is parsed with `python3`, so that binary must be available.
