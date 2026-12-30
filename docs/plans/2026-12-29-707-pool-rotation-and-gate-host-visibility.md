# Pool Rotation, `codeo go` Spillover Reporting, and `codeo gate` Test-Host Visibility

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

**Goal:** Close three operational gaps when running from a lower-powered controller host: (1) surface `home-launch.sh` / `codeo-pool.sh` controller-spillover notices on stderr during non-`--verbose` `codeo go` runs whenever spillover to `local` occurs; (2) persist a round-robin tie-breaking cursor in `codeo-pool.sh pick` (both single-host and `--all`) so equal-priority, equal-load-score workers rotate across consecutive calls; and (3) record and display active Linux/macOS execution hosts (and any `linuxMode=optional` controller fallback reason) across `gate.run`, `codeo gate status`, live `codeo gate` progress lines alongside `[done/total]`, and the PR proof comment.

**Architecture:**
- **Spillover visibility (`templates/containers/.devcontainer/codeo`):** Extend `go_notices` (which filters the captured step-7 output after `go_start_container` on non-`--verbose` runs) to forward `home-launch: spilling over to local...` and `pool: spilling over to local...` lines to stderr when `go_host == local`. Under `--verbose`, `go_capture_loop` already streams them once without duplication; when a primary worker is chosen (`go_host != local`), no spillover line is emitted.
- **Equal-load rotation (`templates/containers/.devcontainer/codeo-pool.sh`):** Read and atomically persist a round-robin cursor in `$(serve_home)/pool-pick.cursor` inside `cmd_pick` (skipped on explicit `--host <name>`). Compute starting offset `first = (index(last_pick) + 1) % ccount` (default `0`) and break `(cover, cprio, cscore)` ties by rotated offset `rot = (i - first + ccount) % ccount` for both single-host pick and `--all`, persisting the top-ranked chosen host name.
- **Gate host visibility (`scripts/gate.sh`):** Maintain active-host globals (`GATE_LINUX_HOST_ACTIVE`, `GATE_LINUX_FALLBACK_REASON`, `GATE_MAC_HOST_ACTIVE`) for `gate.run` / `cmd_status`, plus executed-host globals (`GATE_LINUX_EXEC_HOST`, `GATE_LINUX_EXEC_FALLBACK`, `GATE_MAC_EXEC_HOST`) for `proof_comment`. Write sanitized single-line `linux_host=`, `linux_fallback=`, and `mac_host=` keys atomically in `gate_run_write`, display `codeo gate: active linux host: ...` and `codeo gate: active mac host: ...` in `cmd_status` when present, thread an optional `lhost` argument through `gate_prog_start` / `gate_prog_spin_start` so live Linux progress lines preserve `on <lhost>` alongside `[done/total]` counts, and include `- linux host: ...` (noting controller fallback when `linuxMode=optional` fell back to `local`) and `- mac host: ...` in `proof_comment`.

**Tech Stack:** Bash (`set -euo pipefail` / `set -uo pipefail`), `awk`, `sed`, `jq`, `git`, `shellcheck`, template sync via `tools/man-embed.sh` and `scripts/containers.sh --stamp` / `--force`.

## Global Constraints

- Preserve `gate.linuxMode=required` fail-closed exit `4` behavior and `gate.linuxMode=optional` local fallback semantics.
- Preserve existing `codeo gate: lock: busy: PR #<N>, phase: <phase>, pid <pid>, since <ts>` line formatting and `first failure: <file>` notice formatting so existing callers and tests remain compatible.
- Sanitize and redact all strings written to `gate.run` and PR proof comments (`redact_text`, control-char stripping, inline backtick escaping).
- Edit managed container templates under `templates/containers/.devcontainer/` first, then run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, and `bash scripts/containers.sh --force` so `.devcontainer/` and `templates/containers.manifest` stay in sync.
- Do not introduce undocumented `CODEO_*` environment variables (`tests/env-docs.test.sh`).

## File Structure

- `templates/containers/.devcontainer/codeo` (and synced `.devcontainer/codeo`)
- `templates/containers/.devcontainer/codeo-pool.sh` (and synced `.devcontainer/codeo-pool.sh`)
- `templates/containers/.devcontainer/codeo.1` (and synced `.devcontainer/codeo.1`)
- `templates/containers.manifest`
- `scripts/gate.sh`
- `docs/gate.md`
- `tests/codeo-command-go-done-serve.test.sh`
- `tests/pool-scheduling.test.sh`
- `tests/gate-linux.test.sh`
- `tests/gate.test.sh`
- `changelog.d/707.md`

## Tasks

- [ ] **Task 1: Surface `codeo go` controller-spillover notices on non-`--verbose` runs (TDD)**
  - Add failing tests in `tests/codeo-command-go-done-serve.test.sh` verifying: (a) when `home-launch.sh` spills over to `local` and emits `home-launch: spilling over to local (...)`, `codeo go <N>` without `--verbose` prints the spillover reason on stderr while keeping stdout to the 3 lines; (b) when host-side `codeo issue` / `codeo-pool.sh` spills over to `local` and emits `pool: spilling over to local (...)`, `codeo go <N>` without `--verbose` prints it on stderr; (c) when a primary worker is selected, no spillover notice is printed.
  - Update `go_notices` and its caller in `templates/containers/.devcontainer/codeo`, sync `.devcontainer/codeo`, and confirm the tests pass.
  - **Proof of done:** `bash tests/codeo-command-go-done-serve.test.sh` exits `0` and prints `all cases passed`.

- [ ] **Task 2: Add round-robin tie-breaking cursor to `codeo-pool.sh pick` (TDD)**
  - Add failing tests in `tests/pool-scheduling.test.sh` verifying: (a) consecutive `codeo-pool.sh pick` calls across equally loaded, same-priority workers rotate (`spark` → `ubuntu` → `spark`); (b) consecutive `codeo-pool.sh pick --linux-worker --all` (and `--format target --all`) calls rotate the first-selected worker while keeping all healthy candidates ranked; (c) differing load scores still strictly pick the least-loaded worker regardless of cursor; (d) explicit `--host <name>` bypasses and does not advance rotation.
  - Implement persisted atomic cursor `$(serve_home)/pool-pick.cursor` and rotated tie-breaking in `cmd_pick` in `templates/containers/.devcontainer/codeo-pool.sh`, update its help/comments, sync `.devcontainer/codeo-pool.sh`, and confirm tests pass.
  - **Proof of done:** `bash tests/pool-scheduling.test.sh` exits `0` and prints `all cases passed`.

- [ ] **Task 3: Record and display active/executed hosts and fallback reason in `scripts/gate.sh` (TDD)**
  - Add failing tests in `tests/gate-linux.test.sh` and `tests/gate.test.sh` verifying:
    - `gate.run` and `codeo gate status` display `active linux host:` (worker name, updated immediately on pool failover, or `local (fallback: ...)` when `linuxMode=optional` falls back) and `active mac host:` while tests run.
    - Live `codeo gate` progress lines show `on <host>` (worker label, `local`, or `local (fallback)`) alongside `[done/total]` Linux test counts.
    - PR proof comment includes `- linux host: ...` (noting controller fallback when `linuxMode=optional` fell back to `local`) and `- mac host: ...` (when macOS suites ran).
    - `gate.linuxMode=required` continues to exit `4` fail-closed when no Linux worker is available.
  - Update `gate_run_write`, `gate_prog_spin_start`, `gate_prog_start`, `gate_exec`, `mac_start`, `mac_cancel`, `mac_wait`, `gate_run_linux_remote`, `run_gates`, `proof_comment`, `run_pr`, `gate_lock_take`, and `cmd_status` in `scripts/gate.sh`.
  - **Proof of done:** `bash tests/gate-linux.test.sh` and `bash tests/gate.test.sh` exit `0` and print `all cases passed`.

- [ ] **Task 4: Update documentation, man page, templates, and changelog**
  - Update `docs/gate.md` (`Remote Linux worker` and status/progress/proof comment behavior), `templates/containers/.devcontainer/codeo.1`, and help text in `templates/containers/.devcontainer/codeo` and `scripts/gate.sh`.
  - Add `changelog.d/707.md`.
  - Run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, and `bash scripts/containers.sh --force`.
  - **Proof of done:** `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/manpage.test.sh`, `bash tests/man-embed.test.sh`, `bash tests/template-manifest.test.sh`, `bash tests/env-docs.test.sh`, and `bash tests/links.test.sh` all exit `0`.
