# Issue #729 — init

| | |
|---|---|
| Issue | [#729](https://github.com/kbajpai/codeo/issues/729) |
| Branch | `fix/729-release-tty-sigint` |
| Owner | `kbajpai` |
| Base | `main` at `efba3daab2b753ab518d8d6403501bc0adcddc47` |
| Updated | 2026-12-29 |

## Where this stands

Branch `fix/729-release-tty-sigint` cut off `main` at `efba3daab2b753ab518d8d6403501bc0adcddc47` and pushed; workflow lock taken. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Fix the TTY `--dry-run` `SIGINT` regression in `scripts/release.sh` by running the test suite and gate commands in the foreground while the progress watcher runs in the background, and scrub `ANTIGRAVITY_*` environment variables in `tests/run.sh` so test runs stay hermetic when launched from an Antigravity host session.

**Acceptance criteria (verbatim from #729):**

- [ ] On a terminal, `scripts/release.sh` runs `--dry-run` tests and gate commands in the foreground (with the progress watcher in the background) so child processes inherit default `SIGINT`/`SIGQUIT` and `codeo release --dry-run` passes SIGINT-sensitive tests.
- [ ] `tests/run.sh` scrubs `ANTIGRAVITY_*` variables alongside `CODEO_*` so tests stay hermetic when run from an Antigravity session.
- [ ] Tests cover both fixes (`tests/release-runner.test.sh` and `tests/run.test.sh`).

## Log

- 2026-12-29 — initialized: branch fix/729-release-tty-sigint off main at efba3daab2b753ab518d8d6403501bc0adcddc47 · cost: unavailable · time: unavailable
