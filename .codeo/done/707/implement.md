# Issue #707 — implement

| | |
|---|---|
| Issue | [#707](https://github.com/kbajpai/codeo/issues/707) |
| Branch | `feat/707-feat-pool-gate-surface-codeo` |
| Plan | `docs/plans/2026-12-29-707-pool-rotation-and-gate-host-visibility.md` |
| Updated | 2026-12-29 |

## Where this stands

All four plan tasks implemented with TDD, verified against static checks and targeted behavioral suites, and handed off to `/codeo:qc`.

## Questions

None.

## Outcome

- **Task 1 (`codeo go` spillover visibility):** Updated `go_notices` and `cmd_go` in `templates/containers/.devcontainer/codeo` (and synced `.devcontainer/codeo`) to forward `home-launch: spilling over to local...` and `pool: spilling over to local...` lines to stderr on non-`--verbose` runs when `go_host == local` (silent when a primary worker is chosen). Added TDD test `t_go_quiet_surfaces_spillover_on_local_and_silent_on_primary` in `tests/codeo-command-go-done-serve.test.sh`.
- **Task 2 (`codeo-pool.sh pick` round-robin rotation):** Added persisted atomic cursor `$(serve_home)/pool-pick.cursor` and rotated `(cover, cprio, cscore, rot)` tie-breaking in `cmd_pick` in `templates/containers/.devcontainer/codeo-pool.sh` (and synced `.devcontainer/codeo-pool.sh`) for both single-host pick and `--all` while preserving under-threshold/priority/load-score precedence and explicit `--host` bypass. Added TDD test `t_pick_rotates_equal_load_workers_and_preserves_load_precedence` in `tests/pool-scheduling.test.sh`.
- **Task 3 (`codeo gate` host visibility & fallback reporting):** Extended `scripts/gate.sh` (`gate_run_write`, `gate_inline_code`, `gate_prog_spin_start`, `gate_prog_start`, `gate_exec`, `mac_start`, `mac_cancel`, `mac_wait`, `gate_run_linux_remote`, `run_gates`, `proof_comment`, `run_pr`, `gate_lock_take`, `cmd_status`) to record active Linux/macOS hosts (and `linuxMode=optional` fallback reasons) in `gate.run`, print `active linux host:` / `active mac host:` in `codeo gate status` (updating immediately on failover or fallback), keep `on <host>` alongside `[done/total]` Linux test counts on live progress lines, and include `- linux host:` (with controller fallback note) and `- mac host:` in the PR proof comment while preserving `linuxMode=required` fail-closed exit 4. Added tests in `tests/gate-linux.test.sh` and `tests/gate.test.sh`.
- **Task 4 (Docs, man page, templates, changelog):** Updated `docs/gate.md`, `templates/containers/.devcontainer/codeo.1`, embedded help/man page via `tools/man-embed.sh`, stamped & synced templates via `scripts/containers.sh --stamp` and `--force` (`templates/containers.manifest`, `.devcontainer/*`), and added `changelog.d/707.md`.
- **Build & checks:** All suite build steps (`true`) passed; `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/template-manifest.test.sh`, `tests/env-docs.test.sh`, `tests/links.test.sh`, `tests/pool-scheduling.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/gate-linux.test.sh`, `tests/gate-mac.test.sh`, and targeted `tests/gate.test.sh` cases passed.
- **Deviations from plan:** None.

## Log

- 2026-12-29 — implemented all 4 tasks of docs/plans/2026-12-29-707-pool-rotation-and-gate-host-visibility.md · cost: unavailable · time: unavailable
