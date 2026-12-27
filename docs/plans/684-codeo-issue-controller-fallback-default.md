# Plan: Issue #684 — `codeo issue` controller fallback default

> **Issue:** [#684](https://github.com/kbajpai/codeo/issues/684) — fix(serve): `codeo issue` ignores the pool's implicit fallback default for the controller
> **Branch:** `fix/684-fix-serve-codeo-issue-ignores`

## Problem

On a pool controller with workers in `pool.conf` and neither `controller_role` nor `priority` set in `serve.conf`, `codeo-pool.sh` (`effective_priority` and `tier_label`) treats `local` as a fallback host (priority `100`, `TIER=fallback`). However, `codeo issue <N>` (`cmd_issue` in `.devcontainer/codeo`) initializes `ctrl_fallback=0` and only sets `ctrl_fallback=1` when `serve.conf` explicitly specifies `controller_role=fallback` or `priority > 10`. As a result, `codeo serve hosts` shows `local` as `fallback` while bare `codeo issue <N>` still starts workspaces on the controller and prints the legacy `#405` local-start note.

In addition, `cmd_issue` checked `-s "$pool_home/pool.conf"`, which treats a comments/whitespace-only `pool.conf` as having workers, whereas `codeo-pool.sh` (`pool_lines`) ignores blank lines and `#` comments (`has_workers=0`).

## Architecture & Decision Flow

```mermaid
flowchart TD
    A["codeo issue N (container or worktree)"] --> B{"serve_role == controller<br/>AND pool_has_workers(pool.conf)?"}
    B -- "no (no workers / empty / comments-only / unconfigured / worker)" --> L["Start on controller<br/>(no pool note)"]
    B -- "yes (has_pool_workers = 1)" --> C{"CODEO_ISSUE_QUIET_POOL_NOTE set?<br/>(codeo go fallback)"}
    C -- "yes" --> L
    C -- "no" --> D{"controller_is_fallback(serve.conf)?"}
    D -- "controller_role=fallback<br/>OR priority > 10<br/>OR (neither controller_role=active nor priority <= 10)" --> F["ctrl_fallback = 1"]
    D -- "controller_role=active (without priority > 10)<br/>OR priority <= 10 (without controller_role=fallback)" --> ACT["ctrl_fallback = 0"]
    F --> H{"--host local (no --caps)?"}
    H -- "yes" --> L
    H -- "no" --> P["codeo-pool.sh pick [--host ...] [--caps ...]"]
    P -- "worker" --> R["codeo-pool.sh start <worker> N branch"]
    P -- "local (spillover notice already printed)" --> L
    ACT --> REQ{"--host or --caps passed?"}
    REQ -- "yes" --> H
    REQ -- "no" --> N["Start on controller<br/>(container prints pool note)"]
```

### Role Agreement Matrix (`codeo serve hosts` vs `codeo issue`)

| Pool state | `serve.conf` | `codeo-pool.sh` `effective_priority` | `codeo serve hosts` `TIER` | `codeo issue <N>` |
|---|---|---|---|---|
| Workers in `pool.conf` | neither `controller_role` nor `priority` | `100` | `fallback` | Dispatches through pool (`pick` -> `start`) |
| Workers in `pool.conf` | `controller_role=fallback` | `100` | `fallback` | Dispatches through pool (`pick` -> `start`) |
| Workers in `pool.conf` | `controller_role=active` | `10` | `active` | Starts on controller (prints pool note for container) |
| Workers in `pool.conf` | `priority=10` (`<= 10`) | `10` | `p10` | Starts on controller (prints pool note for container) |
| Workers in `pool.conf` | `priority=11` (`> 10`) | `11` | `p11` | Dispatches through pool (`pick` -> `start`) |
| Workers in `pool.conf` | any (with `--host local`) | — | — | Starts on controller (no pool note) |
| No workers (absent / empty / comments-only `pool.conf`) | any | `10` | `local` | Starts on controller (no pool note) |

## Implementation Tasks

1. **Add helpers and update `cmd_issue` in `templates/containers/.devcontainer/codeo`:**
   - Add `pool_has_workers <pool_conf>` (matching `codeo-pool.sh`'s `pool_lines`: skips CR, blank lines, and `#` comment lines) and reuse it in `list_pool_has_hosts` and `cmd_issue`.
   - Add `controller_is_fallback <serve_conf>` (first-match key parsing matching `conf_value` in `codeo-pool.sh`; returns 0 when `controller_role=fallback`, or valid `priority > 10`, or neither `controller_role=active` nor valid `priority <= 10`).
   - Update `cmd_issue` to use `pool_has_workers` and `controller_is_fallback` (still bypassed when `CODEO_ISSUE_QUIET_POOL_NOTE` is set by `codeo go`'s local fallback).
   - Update `codeo issue --help` (and check `codeo serve --help`) to document the implicit fallback default and how to opt out (`codeo serve set local --active`, `controller_role=active`, `priority <= 10`, or `--host local`).

2. **Update documentation and changelog:**
   - Update `templates/containers/.devcontainer/codeo.1` (`codeo issue` and `codeo serve` sections), keeping every input text line `<= 80` bytes.
   - Update `.devcontainer/README.md` (`codeo issue` description and `## A pool of hosts` / `Priority, load-aware scheduling, and controller fallback`), explicitly noting the behavior change for existing pools and how to opt out.
   - Add `changelog.d/684.md` explicitly describing the behavior change for existing pools and opt-out options.

3. **Embed man page and regenerate container files:**
   - Run `bash tools/man-embed.sh` to embed the updated `codeo.1` into `templates/containers/.devcontainer/codeo`.
   - Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` to sync `templates/containers.manifest`, `.devcontainer/codeo`, and `.devcontainer/codeo.1`.

4. **Update and expand tests (TDD):**
   - Enhance `pool_stub` in `tests/fixtures/codeo-command-lib.sh` to support `pick` (`pick_out`, `pick_err`, `pick_rc`, defaulting to `local`) and `start` (`start_rc`).
   - Update `tests/codeo-command.test.sh`: replace the legacy `#405` default-local test (`t_issue_notes_the_local_start_on_a_controller`) with tests verifying default fallback auto-dispatch with workers, local start with note when `controller_role=active` or `priority=10`, auto-dispatch when `controller_role=fallback` or `priority=11`, local start without note with `--host local`, and local start without note when `pool.conf` is absent, empty, or comments-only.
   - Expand `tests/pool-scheduling.test.sh` to test all acceptance criteria and assert direct agreement between `codeo serve hosts` (`codeo-pool.sh hosts`) and `codeo issue` across all six configurations (`default with workers`, `controller_role=active`, `controller_role=fallback`, `priority=10`, `priority=11`, and `no workers`), plus `--host local`.

5. **Verification & QC:**
   - Run `bash scripts/containers.sh --check`, `bash tools/man-embed.sh --check`, `bash tools/shellcheck.sh`, `bash scripts/dossier-check.sh .codeo/684`, `bash scripts/overlap.sh --outside 684 --base origin/main`, `bash tests/manpage.test.sh`, `bash tests/mac-check.sh`, and full `bash tests/run.sh` in a clean detached environment.
