# Issue #355 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/355 |
| Branch | `fix/355-fix-review-sh-status-reporting` |
| Updated | 2026-12-12 |

## Where this stands

Plan approved by the engineer and written to `docs/plans/2026-12-12-agy-timeout-fallback-355.md` (left unstaged). Nothing is open; the next step is `/codeo:implement`.

## Questions

None.

## Notes

- 2026-12-12 — shape: an implementation plan under `docs/plans/`, no separate reference doc (a small fix; `docs/review-engine.md` is updated by the plan's last task).
- 2026-12-12 — design calls made without a question, each the issue's own requirement or a default with one sensible answer: one shared lookup `codeo_timeout_bin` in `lib/env.sh`; `status` passes `-k 5`, so exit 137 reads as `unknown` beside 124; the other `command -v timeout` sites (`doctor.sh` plugin-allow and wiki, `wiki.sh`, `live.sh`, `hooks/live-signal.sh`, `.devcontainer/`) are left alone.
- 2026-12-12 — `engineering:system-design` and `engineering:architecture` were not used: no new component or technology choice, and the plugin is not installed here.
- 2026-12-12 — footprint draft compared with `inflight.sh --except 355`: #368, #334 and #365 are all at `init` with no footprint and `changed: none`, so there is nothing to compare yet and no overlap question. #368 (`wiki.sh`) and #365 (GNU-only `date -u`) may later touch `scripts/` files; `overlap.sh` runs again at the hand-off.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-agy-timeout-fallback-355.md` (unstaged, approved) |
| Shape | an implementation plan under `docs/plans/`, four tasks; no separate reference doc |

**Decisions.** One shared lookup, `codeo_timeout_bin` in `lib/env.sh` (`timeout`, else `gtimeout`, else nothing), used by `review.sh status`, `review.sh run` and `doctor.sh`'s `agy` check. `status` probes under `-k 5 20` and reads exit 137 as `unknown` beside 124, 126 and 127; with no binary it runs unbounded, as `run` does. Tests use a `stub-timeout.sh` fixture, so none needs a real timeout binary.

**Rejected.** The lookup copied into each script (two lists to keep equal); a bash watchdog as a third fallback (the issue asks for unbounded); moving the other `command -v timeout` sites (`doctor.sh` plugin-allow and wiki, `wiki.sh`, `live.sh`, `hooks/live-signal.sh`, `.devcontainer/`) to the helper (not in the issue).

**Documentation pages the plan changes.** `docs/review-engine.md` (introduction, Settings, Limits), the `agy` row in `docs/troubleshooting.md`, and `changelog.d/355.md`. No wiki module.

**Intake questions resolved.** None; intake left none open. `overlap.sh 355` printed nothing, and no exclusive resource is named, so no lease was taken.

### Footprint

```
files:      lib/env.sh, scripts/review.sh, scripts/doctor.sh, tests/fixtures/stub-timeout.sh, tests/env.test.sh, tests/review.test.sh, tests/doctor.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/troubleshooting.md, changelog.d/355.md, docs/plans/2026-12-12-agy-timeout-fallback-355.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-12 — draft presented for approval: .codeo/355/plan-draft.md, no question raised · cost: codeo 1.1.1 · 4m · fable-5-2 136k in + 1.5M cached / 23k out · time: model 3m31s · tools 0m20s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m51s · on linux-x86_64
- 2026-12-12 — planned: docs/plans/2026-12-12-agy-timeout-fallback-355.md · cost: codeo 1.1.1 · 11m · fable-5-2 140k in + 1.9M cached / 25k out · sonnet-5-5 136k in + 177k cached / 2k out · · time: model 3m53s · tools 0m37s · network 0m00s · engineer 6m13s · idle 0m00s · wall 10m43s · on linux-x86_64
