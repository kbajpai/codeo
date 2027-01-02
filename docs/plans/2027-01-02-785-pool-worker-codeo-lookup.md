# Pool Worker `codeo` Lookup Unification (#785)

## Goal

Every SSH caller that runs `codeo` on a pool worker finds the same `codeo` in the same order:

1. `path=` directories from the worker's `serve.conf`
2. Login `PATH`
3. Install directories (`$HOME/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`)

While keeping host scripts Bash 3.2 and BSD safe, leaving pool update's own `path=` handling (#768) untouched, and letting a shell function or alias named `codeo` in a worker's profile continue to win for `codeo-pool.sh`.

## Current Gaps

| Caller | `serve.conf` `path=` | Login `PATH` | Install dirs |
|---|---|---|---|
| `codeo update` / `--check` (`upd_worker` + `upd_worker_env`) | yes | yes | yes |
| Behind-version hint (`upd_drift_summary`) | **no** | yes | yes |
| `codeo-pool.sh` (`remote`, `holds_on`, `cmd_run`, `cmd_start`, `cmd_list`) | partial (only after `serve env` succeeds) | yes | **no** |
| `codeo-serve.sh` (`cmd_sync` register, `cmd_uninstall` deauthorize) | **no** | yes | **no** |

## Architecture & Changes

```mermaid
flowchart LR
    C["Controller SSH caller"] --> P["Read serve.conf path= (validated)"]
    P --> L["Lookup: path= -> login PATH -> ~/.local/bin:/opt/homebrew/bin:/usr/local/bin"]
    L --> R["Run with path= and install dirs ahead of login PATH (Bash 4.3+ safe)"]
```

### Task 1: Behind-version hint (`templates/containers/.devcontainer/codeo`)

1. Harden `upd_conf_read` to guard `[ ! -r "$h/serve.conf" ]` alongside `[ ! -f "$h/serve.conf" ]` so an unreadable `serve.conf` yields empty output instead of failing `cat`.
2. Extend `upd_worker_env <user> <address> <port> [<limit> [<read-only>]]`:
   - Default `<limit>` to `$UPD_WORKER_LIMIT` and `<read-only>` to empty.
   - When `upd_check` or `<read-only>` is non-empty, run `upd_conf_read` with `<limit>` and return its exit status on SSH failure; on normal runs return non-zero on non-127 SSH failure (and on fallback `upd_conf_read` failure).
   - Keep `upd_worker` calling `upd_worker_env "$2" "$3" "$4" || true` so existing worker update error reporting is unchanged.
3. Update `upd_drift_summary`'s behind-hint loop to call:
   `upd_worker_env "$wuser" "$waddr" "$wport" "$UPD_PROBE_LIMIT" 1 && upd_remote "$wuser" "$waddr" "$wport" "${upd_env}\"\$c\" --version" "$UPD_PROBE_LIMIT"`
   so each worker's `serve.conf` `path=` is read read-only (with the 20 s probe limit), unreachable workers fail fast on the first SSH call with `could not check pool worker <name>`, and `upd_remote` resolves `"$c"` in `path=` → login `PATH` → install dirs and executes with `path=` ahead of install dirs ahead of login `PATH`.
4. Update the `upd_remote` header comment (keeping lines <= 120 cols) and `codeo update --help` text to remove the old limitation note.

### Task 2: Pool & serve SSH callers (`templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-serve.sh`)

1. Add Bash 3.2-safe helpers in `codeo-pool.sh`:
   - `worker_conf_path_snippet`: single-quote-free POSIX/Bash 3.2 snippet locating `$h/serve.conf` (matching `serve_home` for `@CODENAME@`), reading the first `path=` line without sourcing, and clearing `$p` unless it matches `valid_conf_path` rules.
   - `parse_worker_env <envout>`: shared parser for `codeo serve env` output used by `cmd_run`, `cmd_start`, and `cmd_list`, setting `wpath` and `wextra` (`export DOCKER_HOST=...; export DOCKER_CONFIG=...; `) with strict `valid_conf_path` / `valid_conf_setting` validation (returning 1 on bad values).
   - `worker_cmd <wpath_or_empty> <wextra> <codeo_args>`: builds `bash -lc '...'` that:
     - Uses `p=$wpath` when provided, else runs `worker_conf_path_snippet`.
     - Preserves profile functions and aliases (`case $(type -t codeo 2>/dev/null || true) in function|alias) PATH=${p:+$p:}$PATH:$d; export PATH; <wextra>codeo <args> ;;`), ensuring `codeo` is the first word of a simple command so Bash expands aliases.
     - Otherwise resolves `c=$(PATH=${p:+$p:}$PATH:$d; type -P codeo || true)` in the exact `path=` → login `PATH` → install dirs order, exports `PATH=${p:+$p:}$d:$PATH` so `#!/usr/bin/env bash` finds Bash 4.3+ on macOS, and runs `<wextra>"${c:-codeo}" <args>`.
     - Remains safe under `set -e` in a worker's `.profile`.
2. Route every SSH invocation in `codeo-pool.sh` (`remote`, `holds_on`, `cmd_run`, `cmd_start`, `cmd_list`) through `worker_cmd`.
3. Add matching `worker_serve_cmd` in `codeo-serve.sh` for its two worker SSH calls (`cmd_sync` `register` and `cmd_uninstall` `deauthorize`).

### Task 3: Documentation, man page, template sync, and changelog

1. Update `docs/updating.md`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo` (`help update`), and `.devcontainer/README.md` to remove the old limitation note and document the unified lookup order.
2. Run in order:
   - `bash tools/man-embed.sh`
   - `bash scripts/containers.sh --stamp`
   - `bash scripts/containers.sh --force`
   - `bash scripts/containers.sh --check`
3. Add `changelog.d/785.md`.

### Task 4: Tests & Verification

1. Update exact-string SSH assertions in `tests/codeo-pool.test.sh`, `tests/serve-multiproject.test.sh`, and `tests/worktree-pool.test.sh`.
2. Add comprehensive tests covering all acceptance criteria:
   - `tests/codeo-pool.test.sh`:
     - Real-shell worker whose only `codeo` is in `~/.local/bin` (outside login `PATH`, with failing old `bash` on login `PATH` and good `bash` in `~/.local/bin`) works for `list`, `start` (`issue`), `holder`, `run shell`, `run open-path`, and `run rm`.
     - Real-shell worker with `codeo` only in `serve.conf` `path=`, and with multiple installs proving `path=` > login `PATH` > install dirs precedence.
     - Real-shell worker with shell function and alias named `codeo` in `.profile` still winning for `codeo-pool.sh`.
   - `tests/codeo-command-update-3.test.sh`:
     - Worker whose only `codeo` is in a `path=` directory is version-checked by the behind hint with no `could not check` note (and read-only under `--check`).
     - Worker with two installs (both `path=` vs login `PATH`, and login `PATH` vs `~/.local/bin`, plus post-pool-update re-check) reports the version of the `codeo` that a pool update updates.
   - `tests/serve-multiproject.test.sh`:
     - `codeo-serve.sh` `sync` and `uninstall` find `codeo` in an install directory outside login `PATH`.
3. Run `bash tools/shellcheck.sh`, `bash scripts/containers.sh --check`, `/bin/bash -n` on host scripts, and `bash tests/run.sh codeo-command serve pool template-manifest man-embed manpage gnu-free pipefail-safe system-path changelog readme`.
