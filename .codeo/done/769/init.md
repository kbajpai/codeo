# Issue #769 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/769 |
| Branch | `fix/769-fix-tests-spike-capture-run` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Initialized branch `fix/769-fix-tests-spike-capture-run` off `origin/main` at `b95fe3d8930ba936c995d12d8c26a9c7c2e61864`, claimed `#769`, and handed off to `/codeo:plan` in the issue container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/769 — fix(tests): spike-capture run_all reports a result as missing when its time equals the start marker |
| State | open · labels `bug`, `priority: blocker` |
| Branch | `fix/769-fix-tests-spike-capture-run` off `main` at `b95fe3d8930ba936c995d12d8c26a9c7c2e61864` |
| Board | Ready → In progress |

**Problem.** `run_all` in `tests/fixtures/agy/spike-capture.sh` creates a start marker file and accepts an item's result file only when it is strictly newer than the marker (`-nt`). When filesystem timestamp granularity causes a result written during the run to share the marker's modification time (especially fast stub items like `plugins`), `run_all` reports it as missing, causing `tests/agy-spike-fixtures.test.sh` to fail in `codeo gate` on the WSL host (blocking PR #767 and any other PR gated there). Results written during the run must count even when their timestamp equals the marker's, while older pre-existing results remain stale, using Bash 3.2 and BSD-portable checks.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `run_all` reports `recorded` for an item whose result has the same modification time as the start marker.
- [ ] `run_all` still reports `not-recorded — the item wrote no result` for an item that leaves an older result file untouched, and for one with no result file.
- [ ] A test sets the two times equal on purpose, so it fails on the current code on every host.
- [ ] `tests/agy-spike-fixtures.test.sh` passes on the WSL gate host.

**Out of scope.** The captured agy fixtures and the spike's findings; the changes in PR #767.

**Open at intake.** None.

## Log

- 2027-01-01 — initialized: branch fix/769-fix-tests-spike-capture-run off main at b95fe3d8930ba936c995d12d8c26a9c7c2e61864 · cost: codeo 1.15.0 · 140m · gemini-4-neon-high 383k in + 2.1M cached / 6k out · time: model 0m28s · tools 0m22s · network 0m27s · engineer 0m00s · idle 138m41s · wall 139m58s · on unrecorded
