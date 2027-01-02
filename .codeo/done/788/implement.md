# Issue #788 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/788 |
| Branch | `fix/788-fix-release-subshell-can-kill` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 complete for Tasks 1–3 (`16a4b4fb`); build (`true`) exits 0, `shellcheck`, `containers.sh --check`, and `tests/run.sh release spinner-stops gnu-free pipefail-safe system-path changelog script-help` all pass, and pre-flight checks (`dossier-check.sh`, `overlap.sh --outside 788`) are clean. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- 2027-01-02 — Combined Tasks 1–3 into one clean implementation commit (`16a4b4fb`). No shared environment configured.

## Outcome

### Round 1

Plan: `docs/plans/2027-01-02-788-release-watcher-owner.md`, Tasks 1–3 completed.

**Built:**
- Tasks 1–3 (`16a4b4fb`): added `_rel_watch_owner=""` and `${BASH_SUBSHELL:-0}` ownership guards to `rel_dry_test_watch_stop`, `rel_dry_test_watch_start`, and `rel_gate_watch_start` in `scripts/release.sh`; updated `prepare_libs()` and `t_subshell_does_not_kill_parent_spinner` and added `t_release_watch_owner_exit_and_interrupt` (testing subshell stop/start no-ops, cursor preservation, and parent watcher stop + cursor restoration via `rel_cleanup` on both normal `EXIT` and `SIGINT`) in `tests/spinner-stops.test.sh`; added `changelog.d/788.md`.

**Documentation changed:** No page under `docs/` changed; added `changelog.d/788.md`.

**Build result:** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Verification:**
- `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `bash scripts/containers.sh --check` → exit 0 (all 22 managed files `ok`).
- `bash tests/run.sh release spinner-stops gnu-free pipefail-safe system-path changelog script-help` → exit 0 (`all cases passed`).
- `bash scripts/overlap.sh --outside 788` → empty (exit 0).

**Deviations from the plan:** Combined Tasks 1–3 into one commit (`16a4b4fb`).

## Log

- 2027-01-02 — implemented Tasks 1–3 of docs/plans/2027-01-02-788-release-watcher-owner.md · cost: codeo 1.16.0 · 6m · gemini-4-neon-medium · time: model 1m30s · tools 3m45s · network 0m20s · engineer 0m00s · idle 0m00s · wall 5m35s · on linux-x86_64
