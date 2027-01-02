# Issue #760 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/760 |
| Branch | `fix/760-fix-ui-subshells-inherit-spinner` |
| Updated | 2027-01-02 |

## Where this stands

Round 1 complete for Tasks 1–3 (`bfd0e2ad`, `393950cc`); build (`true`) exits 0 and pre-flight checks (`dossier-check.sh`, `overlap.sh --outside 760`, `containers.sh --check`) are clean. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- 2027-01-02 — `sync-main.sh`: branch already contained `origin/main` (`a28a2e97`). `overlap.sh 760` printed nothing (exit 0). No shared environment configured.

## Outcome

Plan: `docs/plans/2027-01-02-760-spinner-subshell-ownership.md`, Tasks 1–3 completed.

**Built:**
- Tasks 1–2 (`bfd0e2ad`): added `*_spin_owner` and `*_cursor_owner` (`${BASH_SUBSHELL:-0}`) ownership guards to all six spinner helpers (`templates/containers/.devcontainer/codeo`, `lib/ui.sh`, `install.sh`, `scripts/gate.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-container.sh`); stamped and synced `templates/containers.manifest` and `.devcontainer/{codeo,codeo-pool.sh,codeo-container.sh}`; added PTY subshell-ownership regression tests for all six helpers plus the `codeo go` `prog_step_start` / `prog_transient_clear` / `prog_step_done` sequence in `tests/spinner-stops.test.sh`.
- Task 3 (`393950cc`): added `changelog.d/760.md`.

**Documentation changed:** No page under `docs/` changed; added `changelog.d/760.md`.

**Build result:** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` → exit 0 each.

**Pre-flight:** `overlap.sh --outside 760` exited 0; `overlap.sh 760` exited 0; `containers.sh --check` exited 0; `dossier-check.sh .codeo/760` exited 0.

**Deviations from the plan:** Combined Tasks 1 and 2 into one commit (`bfd0e2ad`).

## Log

- 2027-01-02 — implemented Tasks 1–3 of docs/plans/2027-01-02-760-spinner-subshell-ownership.md · cost: codeo 1.15.0 · 160m · gemini-4-neon-high 1.5M in + 37.4M cached / 130k out · gemini-helium-tiered-xhigh 326k in + 2.9M cached / 100k out · time: model 16m36s · tools 8m24s · network 4m56s · engineer 65m14s · idle 64m57s · wall 160m07s · on unrecorded
