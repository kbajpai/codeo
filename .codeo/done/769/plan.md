# Issue #769 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/769 |
| Branch | `fix/769-fix-tests-spike-capture-run` |
| Updated | 2027-01-02 |

## Where this stands

Planned and approved. Next: review and commit `docs/plans/2027-01-02-769-spike-capture-equal-mtime.md`, then run `/codeo:implement`.

## Questions

None.

## Notes

- Checked `inflight.sh --except 769` and `overlap.sh 769`: `#757` (`fix/757-fix-update-pool-update-can`, `close (PR open)`) touches container templates, `.devcontainer/`, `docs/updating.md`, `tests/codeo-command-update-*.test.sh`, `tests/update-live*.sh`, `changelog.d/757.md`, and `docs/plans/2026-12-31-update-pool-report-757.md`; zero overlap with `#769` (`overlap.sh 769` exited 0 with no output).
- No invariants document, no shared environment, and no `wiki` module are configured; `overlay.sh` returned exit 3 (use defaults) for `plan-shape`, `proof-of-done`, and `wiki-rules`.

## Outcome

Plan: `docs/plans/2027-01-02-769-spike-capture-equal-mtime.md` (one pull request, three tasks: code & TDD tests, changelog & portability checks, and WSL gate-host verification).
Shape: an executable implementation plan under `docs/plans/`, with no standalone reference document.

**Decided.**
1. Change `run_all` in `tests/fixtures/agy/spike-capture.sh` from `[ ! -f "$res" ] || [ ! "$res" -nt "$mark" ]` to `[ ! -f "$res" ] || [ "$mark" -nt "$res" ]` (and update its adjacent comment), so results with `mtime(res) >= mtime(mark)` count as this run's result while missing or strictly older files still report `not-recorded — the item wrote no result`, using Bash 3.2 and BSD-portable `test -nt`.
2. Extend `all_run` in `tests/agy-spike-fixtures.test.sh` with deterministic modes using POSIX `touch -r "$work/all-start"` (`all_same_time` for `status: recorded`, `all_same_time_partial` for `status: not-recorded — ...`), add `all_missing` for a missing result file, and tighten `all_stale` to assert the remaining five items still report `recorded`.
3. Verify `tests/agy-spike-fixtures.test.sh` on the WSL gate host via Task 3 (`Runs on: the engineer's host`, shell-neutral commands).

**Rejected.**
- Deleting `$res` before running each item: destroys committed fixture files in the working tree if an item fails or is interrupted.
- Adding `sleep 1` after creating `$mark` or backdating `$mark`: adds delay or GNU/BSD `date` portability issues and still fails a deterministic equal-mtime test (Criterion 3).

**Documentation.** No page under `docs/` moves; `changelog.d/769.md` is added.

**Intake questions resolved.** None (`init.md` had none open at intake).

### Footprint

```
files:      tests/fixtures/agy/spike-capture.sh, tests/agy-spike-fixtures.test.sh, changelog.d/769.md, docs/plans/2027-01-02-769-spike-capture-equal-mtime.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2027-01-02 — planned: docs/plans/2027-01-02-769-spike-capture-equal-mtime.md (engineering:architecture unavailable; applied options/trade-off structure directly) · cost: codeo 1.15.0 · 5m · gemini-4-neon-high 191k in + 2.7M cached / 32k out · time: model 0m34s · tools 3m29s · network 0m04s · engineer 0m45s · idle 0m00s · wall 4m52s · on linux-x86_64
