# Issue #725 — init

| | |
|---|---|
| Issue | [#725](https://github.com/kbajpai/codeo/issues/725) |
| Branch | `fix/725-release-dry-run-hangs-doctor` |
| Owner | `kbajpai` |
| Base | `main` at `abf0ea5e24034f6a42d977a2182cb4bc46165fba` |
| Updated | 2026-12-29 |

## Where this stands

Branch `fix/725-release-dry-run-hangs-doctor` cut off `main` at `abf0ea5e24034f6a42d977a2182cb4bc46165fba` and pushed; workflow lock taken. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Fix the release dry-run hang caused by uutils coreutils `timeout` being stopped by `SIGTTIN` when `doctor.sh` runs `git ls-remote --symref origin HEAD` over SSH on a terminal, prevent test suites from contacting real SSH hosts or reading the engineer's SSH config/keys, and enforce a per-file time limit in `tests/run.sh` so hung test files are terminated and reported as failed.

**Acceptance criteria (verbatim from #725):**

- [ ] With an SSH command that reads from the terminal, `doctor.sh` finishes within its limit and reports the lookup as not verified.
- [ ] `tests/init.test.sh` passes with real SSH made to fail loudly.
- [ ] `tests/run.sh` ends a test file that exceeds a time limit, names it and exits non-zero.

**Out of scope:** Release progress reporting (`#726`).

**Unresolved questions:** Resolved by empirical reproduction on Ubuntu 26.04 (`timeout (uutils coreutils) 0.10.0`): `timeout` puts itself and its child in a new background process group still attached to `/dev/tty`, so a `/dev/tty` read sends `SIGTTIN` to `timeout` itself and stops the whole group in state `T`. Wrapping bounded commands in `trap '' TTIN TTOU` + `setsid --wait` (when available) + `-k 5` prevents `SIGTTIN` stalls across `codeo_run_bounded` and `doctor.sh`.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-29 — initialized: branch fix/725-release-dry-run-hangs-doctor off main at abf0ea5e24034f6a42d977a2182cb4bc46165fba · cost: unavailable · time: unavailable
