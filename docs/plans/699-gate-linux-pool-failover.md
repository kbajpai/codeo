# Plan #699 — Fail Over Across Remaining Linux Pool Workers on Infra Errors and Surface Failure Reason

## Summary

Extend `codeo-pool.sh pick` and `scripts/gate.sh` so `gate.linuxHost: "pool"` fails over across all remaining healthy Linux workers in priority/load order whenever a worker exits with an infrastructure failure (`exit 3`, `124`, `137`, or `255`), and surface the skipped worker's error reason / `linux.log` tail both during pool failover and on `gate.linuxMode: "optional"` fallback.

## Design

```mermaid
flowchart TD
    A["gate_run_linux_remote"] --> B["gate_resolve_linux_candidates"]
    B -->|"pool"| C["codeo-pool.sh pick --linux-worker --format target --all<br/>(fallback to single pick if older script)"]
    B -->|"explicit host"| D["1-element candidate list"]
    C --> E["Deduplicate by target:port, prepare bundle once, start parallel macHost once"]
    D --> E
    E --> F["Dispatch candidate i via SSH + gate-linux.sh"]
    F -->|"exit 0"| G["Return 0 (all Linux suites pass)"]
    F -->|"non-infra fail (PR failure)"| H["mac_cancel + report PR failure (no retry)"]
    F -->|"infra exit 3 / 124 / 137 / 255"| I["Extract sanitized reason + print log tail"]
    I -->|"more pool candidates"| F
    I -->|"exhausted & optional"| J["Keep macHost running; return 10 (local fallback)"]
    I -->|"exhausted & required"| K["mac_cancel; exit 4 (EX_INFRA), keep PR label"]
```

### 1. Ranked candidate listing in `templates/containers/.devcontainer/codeo-pool.sh`

- Add `--all` to `cmd_pick` (and document it in the usage / `--help` text of `codeo-pool.sh`).
- Without `--all`, behavior is unchanged.
- With `--all`, after probing and verifying at least one eligible healthy host exists (`best >= 0`), emit every eligible host (`probed == 0 || cstat[i] == up`) sorted in ascending `(cover, cprio, cscore, index)` order using POSIX `LC_ALL=C sort -k1,1n -k2,2n -k3,3n -k4,4n` (Bash 3.2 & BSD/macOS portable), formatted as `name` or `target` (`<name>\t<user>@<addr>\t<port>`).
- Keep `--linux-worker` filtering intact: `local` and `macos`-only / non-`linux/*` hosts remain excluded.
- Re-stamp and sync `.devcontainer/codeo-pool.sh` and `templates/containers.manifest` via `scripts/containers.sh --stamp && scripts/containers.sh --force && scripts/containers.sh --check`.

### 2. Multi-worker pool failover & surfaced failure diagnostics in `scripts/gate.sh`

- Replace single-host `gate_resolve_linux_host` with `gate_resolve_linux_candidates`, populating `LINUX_CAND_HOSTS`, `LINUX_CAND_PORTS`, `LINUX_CAND_LABELS`:
  - Under `g_linux_host == pool`, invoke `bash "$pscript" pick --linux-worker --format target --all`. If an older installed `codeo-pool.sh` rejects `--all` (`rc == 2` or `usage:` on stderr), fall back automatically to `pick --linux-worker --format target`.
  - Validate each line's `ptarget` (non-empty, not starting with `-`) and port (`1..65535`, default `22`), and deduplicate by `"$ptarget:$pport"` so no worker is attempted more than once per gate run.
  - Under explicit `g_linux_host`, populate the single-element candidate arrays using the existing `user@host[:port]` parser.
- Add `gate_linux_fail_reason <log>` to extract a sanitized single-line error reason (preferring the last `^gate-linux: ` line, else the last non-empty line, stripped of control characters and length-capped).
- In `GATE_LINUX_PIPELINE`, remove any prior `$dir/in`, `$dir/hold`, and `$dir/stream.tar` before `tar`/`mkfifo` so reusing `$dir` across pool retries never hits `mkfifo: File exists`.
- In `gate_run_linux_remote`:
  - Build the git bundle (`repo.bundle`, `gate-linux.sh`, `trusted-config.json`, `suites.tsv`) once and start parallel `mac_start` once before entering the candidate loop.
  - Before each candidate attempt, truncate `$log` (`: > "$log"`), clear per-suite `RES_$k`/`SECS_$k`/`failed_suite`, and clean `$dir/in` `$dir/hold` `$dir/stream.tar`.
  - On `rc == 0`: settle pass and return `0`.
  - On infra exit (`3 | 124 | 137 | 255`): extract `reason`, settle progress line with `(exit $rc)${reason:+: $reason}`, clear partial `RES_$k`/`SECS_$k`, and:
    - If another candidate remains (`cidx + 1 < total`): print stderr notice naming the skipped worker, exit code, reason, and next pool worker, plus `gate_log_tail "$log" 5`, and continue the loop (keeping parallel `mac_start` running uninterrupted).
    - If all candidates are exhausted under `linuxMode == optional`: print stderr fallback notice (including reason) + `gate_log_tail "$log" 10`, keep `mac` running, and return `10`.
    - If all candidates are exhausted under `linuxMode == required`: `mac_cancel`, print stderr infra error + `gate_log_tail "$log" 10`, and `exit "$EX_INFRA"` (preserving exact single-host wording when `total == 1`).
  - On non-infra failure (genuine PR suite failure): `mac_cancel`, fail immediately, and do NOT retry on other workers.

### 3. Documentation, Changelog & Tests

- Update `docs/gate.md` ("Remote Linux worker" section) to document `pool` multi-worker failover across healthy Linux workers and surfaced worker error diagnostics under failover and `optional` fallback.
- Add `changelog.d/699.md`.
- Extend `tests/pool-scheduling.test.sh` to verify `pick --linux-worker --format target --all` priority/load ranking, macOS/local/offline exclusion, and over-threshold ordering.
- Extend `tests/gate-linux.test.sh` to verify:
  1. Multi-worker pool failover when worker #1 exits `3`/`124`/`137`/`255` and worker #2 succeeds (with worker #1 error reason & log tail surfaced and no local fallback).
  2. Pool exhaustion (each failed worker tried once, deduplicated) under both `optional` (falls back to local with surfaced reason/tail) and `required` (exits `4`, keeps PR label).
  3. Non-retry on PR suite failure (worker #1 exits `1` or remapped PR exit code -> fails PR immediately, worker #2 never called).
  4. Parallel `gate.macHost` stays running uninterrupted across Linux pool failover (called once, completes cleanly).
  5. Backward compatibility with an older `codeo-pool.sh` that rejects `--all` with exit `2` / `usage:`.
  6. Explicit single `linuxHost` under `optional` fallback surfaces worker error reason and `linux.log` tail.

## Security & Portability Invariants

- `templates/containers/.devcontainer/codeo-pool.sh` remains Bash 3.2 and BSD/macOS portable (no associative arrays, no GNU-only `sort` flags).
- SSH invocations keep `-o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes --`.
- `CODEO_GATE_APP_KEY_FILE` remains unset for remote Linux SSH dispatches; remote `linux.log` output printed via `gate_linux_fail_reason` and `gate_log_tail` strips control characters.
- `bash scripts/containers.sh --check` and `bash tools/shellcheck.sh` pass with 0 warnings.
