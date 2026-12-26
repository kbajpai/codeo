# Implementation Plan: Fix `codeo gate status` and Busy Message for `gate next` / `watch` (`#635`)

## Problem

When `codeo gate next` (or `codeo gate watch`, which invokes `cmd_next` in a subshell) runs:

1. `cmd_next` calls `gate_lock_take "-"`, setting `gate_run_pr="-"` and writing `pr=-` to `gate.run`.
2. Before a PR is picked from the queue, both `cmd_status` and `gate_lock_take` format `pr=-` as `PR #-`, which looks like a malformed PR number.
3. After `queued_pr` picks PR `$pr`, `cmd_next` overwrites `$gate_run_file` directly (`printf ... > "$gate_run_file"`) without updating `gate_run_pr` (and non-atomically, dropping `phase=`). On the very next phase update (`gate_prog_start` -> `gate_run_write`), `gate_run_write` writes `pr=$gate_run_pr` — putting `-` back into `gate.run` for the rest of the run.
4. Both `codeo gate status` and a second gate command's busy message (`gate_lock_take`) read `pr=` from `gate.run`, so both display `PR #-` instead of `PR #$pr`.

## Changes

1. **Code (`scripts/gate.sh`):**
   - `gate_lock_take [<pr>] [<phase>]`:
     - Default `pr` to `""` and `phase` to `"starting"`.
     - When `flock -n 9` fails (busy), only format `PR #$hpr` when `[[ $hpr =~ ^[1-9][0-9]*$ ]]`:
       - Positive integer `hpr` + non-empty `pid`: `codeo gate: busy: PR #$hpr by pid $pid` (unchanged).
       - Non-numeric/empty `hpr` (e.g. `""` or legacy `"-"`) + non-empty `pid`: `codeo gate: busy: another run holds the lock (pid $pid)` (no `PR #-` / `PR #?`).
       - Missing `pid`: `codeo gate: busy: another run holds the lock` (unchanged).
     - Write the initial `gate.run` via `gate_run_write "$phase"`.
   - `cmd_next`:
     - Acquire the lock with `gate_lock_take "" "checking queue"` instead of `gate_lock_take "-"`.
     - Once `queued_pr` picks `$pr`, update `gate_run_pr=$pr` and `gate_run_started=$(date +%s)` and atomically update `gate.run` via `gate_run_write "starting"` instead of the raw `printf ... > "$gate_run_file"`.
   - `run_pr`:
     - Defensively set `gate_run_pr=$pr` at entry so any caller of `run_pr` always keeps `gate_run_pr` in sync with the PR being validated.
   - `cmd_status`:
     - Only include `PR #$hpr, ` when `[[ $hpr =~ ^[1-9][0-9]*$ ]]`:
       - Numeric `hpr` + `phase`: `codeo gate: lock: busy: PR #$hpr, phase: $phase, pid ${pid:-?}, since $since` (unchanged).
       - Numeric `hpr`, no `phase` (legacy): `codeo gate: lock: busy: PR #$hpr, pid ${pid:-?}, since $since` (unchanged).
       - Non-numeric/empty `hpr` + `phase`: `codeo gate: lock: busy: phase: $phase, pid ${pid:-?}, since $since`.
       - Non-numeric/empty `hpr`, no `phase` (legacy `pr=-`): `codeo gate: lock: busy: pid ${pid:-?}, since $since`.
2. **Tests (`tests/gate.test.sh`):**
   - Add tests (following TDD: verify failing before the fix, passing after) covering:
     - `gate next` **before** a PR is picked (paused while `gh pr list` runs): `gate status` reports `busy: phase: checking queue, pid ...` with no `PR #` on the lock line, and a second gate command (`run` / `next`) exits 75 with `busy: another run holds the lock (pid ...)` and no `PR #`.
     - `gate next` **after** a PR is picked and multiple phase updates have occurred (`tests (1/4)`): `gate status` reports `busy: PR #7, phase: tests (1/4), pid ...` (no `PR #-`), and a second `gate run` and `gate next` exit 75 reporting `busy: PR #7 by pid ...` (no `PR #-`).
     - `gate watch --once` (subshell invocation of `cmd_next`) after phase updates: `gate status` reports `busy: PR #7, phase: tests (1/4), pid ...` and a second `gate run` exits 75 reporting `busy: PR #7 by pid ...`.
     - Legacy `gate.run` containing `pr=-` without `phase=`: neither `gate status` nor a busy second command prints `PR #-`.
3. **Changelog (`changelog.d/635.md`):**
   - Add a `Fixed` fragment for `#635`.

## Verification

- `bash tests/gate.test.sh` (and all `tests/gate*.test.sh`)
- `bash tools/shellcheck.sh`
- `bash scripts/containers.sh --check`
- `bash scripts/dossier-check.sh .codeo/635`
