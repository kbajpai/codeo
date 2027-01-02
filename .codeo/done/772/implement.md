# Issue #772 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/772 |
| Branch | `fix/772-fix-update-failed-removal-ends` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 complete for Tasks 1–2 (`99b7c5ca`, `6901d0d5`); build (`true`) exits 0 and pre-flight checks (`dossier-check.sh`, `overlap.sh --outside 772`, `containers.sh --check`) are clean. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- 2027-01-02 — `sync-main.sh`: branch already contained `origin/main` (`bb9bea9a`). `overlap.sh 772` printed nothing (exit 0). No shared environment configured.

## Outcome

Plan: `docs/plans/2027-01-02-772-upd-cleanup-exit-status.md`, Tasks 1–2 completed.

**Built:**
- Task 1 (`99b7c5ca`): updated `upd_cleanup` in `templates/containers/.devcontainer/codeo` to capture `local status=$?`, guard `exec 2>&"$upd_err_fd"`, `prog_spin_stop`, `rm -rf "$upd_tmp"`, and `rm -f "$upd_new"` with `|| true`, and end with `return "$status"`; stamped and synced `templates/containers.manifest` and `.devcontainer/codeo`; added TDD regression test `t_cleanup_failure_runs_all_removals_and_keeps_exit_status` in `tests/codeo-command-update-3.test.sh` (confirmed RED then GREEN).
- Task 2 (`6901d0d5`): added `changelog.d/772.md` and verified `tools/changelog.sh cat`, `scripts/containers.sh --check`, `tools/shellcheck.sh`, and guard suites.

**Documentation changed:** No page under `docs/` changed; added `changelog.d/772.md`.

**Build result:** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Pre-flight:** `overlap.sh --outside 772` exited 0; `overlap.sh 772` exited 0; `containers.sh --check` exited 0; `dossier-check.sh .codeo/772` exited 0.

**Deviations from the plan:** None.

## Log

- 2027-01-02 — implemented Tasks 1–2 of docs/plans/2027-01-02-772-upd-cleanup-exit-status.md · cost: codeo 1.15.0 · 92m · gemini-4-neon-high 1.3M in + 16.6M cached / 44k out · time: model 8m42s · tools 3m50s · network 2m58s · engineer 64m52s · idle 11m43s · wall 92m05s · on unrecorded
