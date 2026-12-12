# Issue #355 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/355 |
| Branch | `fix/355-fix-review-sh-status-reporting` |
| Updated | 2026-12-12 |

## Where this stands

The plan is drafted and waits for the engineer's approval at the review gate. The draft is `.codeo/355/plan-draft.md` (a working file, not committed); on approval it becomes `docs/plans/2026-12-12-agy-timeout-fallback-355.md`. No question is open: the issue's Key Requirements fix the order (`timeout`, then `gtimeout`, then unbounded) and the bounds.

## Questions

None.

## Notes

- 2026-12-12 — shape: an implementation plan under `docs/plans/`, no separate reference doc (a small fix; `docs/review-engine.md` is updated by the plan's last task).
- 2026-12-12 — design calls made without a question, each the issue's own requirement or a default with one sensible answer: one shared lookup `codeo_timeout_bin` in `lib/env.sh`; `status` passes `-k 5`, so exit 137 reads as `unknown` beside 124; the other `command -v timeout` sites (`doctor.sh` plugin-allow and wiki, `wiki.sh`, `live.sh`, `hooks/live-signal.sh`, `.devcontainer/`) are left alone.
- 2026-12-12 — `engineering:system-design` and `engineering:architecture` were not used: no new component or technology choice, and the plugin is not installed here.
- 2026-12-12 — footprint draft compared with `inflight.sh --except 355`: #368, #334 and #365 are all at `init` with no footprint and `changed: none`, so there is nothing to compare yet and no overlap question. #368 (`wiki.sh`) and #365 (GNU-only `date -u`) may later touch `scripts/` files; `overlap.sh` runs again at the hand-off.

### Footprint

```
files:      lib/env.sh, scripts/review.sh, scripts/doctor.sh, tests/fixtures/stub-timeout.sh, tests/env.test.sh, tests/review.test.sh, tests/doctor.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/troubleshooting.md, changelog.d/355.md, docs/plans/2026-12-12-agy-timeout-fallback-355.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-12 — draft presented for approval: .codeo/355/plan-draft.md, no question raised · cost: codeo 1.1.1 · 4m · fable-5-2 136k in + 1.5M cached / 23k out · time: model 3m31s · tools 0m20s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m51s · on linux-x86_64
