# Issue #367 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/367 |
| Branch | `feat/367-use-gtimeout-fallback-across-all` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

The plan is drafted in `.codeo/367/plan-draft.md` (a working file, not committed) and is at the review gate, waiting for the engineer to approve it, ask for changes or reject it. No question is open. After approval the plan is written to `docs/plans/2026-12-13-gtimeout-fallback-remaining-367.md` and the footprint is checked with `overlap.sh`.

## Questions

None.

## Notes

- 2026-12-13 — shape: an implementation plan under `docs/plans/`, no separate reference doc (a small change that repeats #355's pattern; `docs/handoff.md` is updated by the plan's last task).
- 2026-12-13 — #355 has landed (`42175dc`), so the shared helper the issue asks for already exists: `codeo_timeout_bin` in `lib/env.sh`. The plan reuses it and changes neither `lib/env.sh` nor `scripts/review.sh`.
- 2026-12-13 — design calls made without a question, each the issue's own requirement or a default with one sensible answer: the five plugin-side sites (`doctor.sh` ×2, `wiki.sh`, `live.sh`, `hooks/live-signal.sh`) take their binary from the helper, the hook sourcing `lib/env.sh` only in its no-lock branch and staying silent when that fails; the three standalone scripts (`codeo-serve.sh`, `codeo`, `install.sh`) carry the same lookup inline in a bash 3.2 form; `.devcontainer/scripts/plugins.sh` (unguarded `timeout`, container only) and the `bounded` watchdogs of `codeo-pool.sh` and `home-launch.sh` are left alone.
- 2026-12-13 — `shellcheck` prints 47 findings on the scripts this plan touches as they stand on `main`, so the plan's closing check is "no finding on a line this branch adds or changes", not a clean run; shellcheck in CI is #366's.
- 2026-12-13 — `engineering:system-design` and `engineering:architecture` were not used: no new component or technology choice, and the plugin is not installed here.
- 2026-12-13 — footprint draft compared with `inflight.sh --except 367`: #366 (`feat/366-run-shellcheck-ci-add-macos`, kbajpai) is at `init` with no footprint and `changed: none`, so there is nothing to compare yet and no overlap question. It may later touch the same scripts to clear shellcheck findings; `overlap.sh` runs again at the hand-off.

### Footprint

```
files:      scripts/doctor.sh, scripts/wiki.sh, scripts/live.sh, hooks/live-signal.sh, install.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-serve.sh, .devcontainer/codeo, .devcontainer/codeo-serve.sh, templates/containers.manifest, tests/doctor.test.sh, tests/wiki.test.sh, tests/live.test.sh, tests/live-signal.test.sh, tests/serve.test.sh, tests/codeo-command-update-2.test.sh, tests/install.test.sh, docs/handoff.md, changelog.d/367.md, docs/plans/2026-12-13-gtimeout-fallback-remaining-367.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — draft at the review gate: `.codeo/367/plan-draft.md`, no questions raised; `engineering:*` skills unavailable · cost: codeo 1.1.1 · 5m · fable-5-2 145k in + 1.9M cached / 30k out · time: model 4m20s · tools 0m26s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m46s · on linux-x86_64
