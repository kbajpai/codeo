# Issue #726 — init

| | |
|---|---|
| Issue | [#726](https://github.com/kbajpai/codeo/issues/726) |
| Branch | `feat/726-release-live-progress` |
| Owner | `kbajpai` |
| Base | `main` at `abf0ea5e24034f6a42d977a2182cb4bc46165fba` |
| Updated | 2026-12-29 |

## Where this stands

Branch `feat/726-release-live-progress` cut off `main` at `abf0ea5e24034f6a42d977a2182cb4bc46165fba` and pushed; workflow lock taken. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Ensure `codeo release` and `/codeo:release` show live progress throughout every release step — including live elapsed time on a terminal, live test file counts during `--dry-run`, live gate progress during live gate runs, and visible step progress when run off a terminal via `/codeo:release` — while preserving stdout, exit codes, and `CODEO_PROGRESS=0` silence.

**Acceptance criteria (verbatim from #726):**

- [ ] On a terminal, every `codeo release` step shows a start, a live elapsed time and a finish.
- [ ] During the `--dry-run` test suite, completed and total test file counts appear as files finish.
- [ ] During a live gate run, progress appears while the gate runs.
- [ ] A `/codeo:release` run shows the engineer each step while the release is still running.
- [ ] With `CODEO_PROGRESS=0`, no progress is printed.
- [ ] Tests cover the above.

**Out of scope:** Progress in other skills and commands (a follow-up); the hang in `tests/init.test.sh` and `doctor.sh` (`#725`).

**Unresolved questions:** None.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-29 — initialized: branch feat/726-release-live-progress off main at abf0ea5e24034f6a42d977a2182cb4bc46165fba · cost: unavailable · time: unavailable
