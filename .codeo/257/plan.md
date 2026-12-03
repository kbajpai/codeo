# Issue #257 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/257 |
| Branch | `docs/257-correct-wording-leftovers-239-243` |
| Updated | 2026-12-03 |

## Where this stands

Round 1. No question was raised: every sentence the issue names was found and what each must say follows from the code. The draft is at `.codeo/257/plan-draft.md`, waiting for the engineer to approve, change or reject it. Nothing is saved under `docs/plans/` yet.

## Questions

None.

## Notes

Calls I made without asking. Say so at the review if any is wrong.

- **The doctor sentence moved out of the README.** The issue names `README.md:508`; #261 made the README a landing page and the sentence is now `docs/troubleshooting.md:7`. The plan corrects it there. `README.md` says "check" wherever it mentions `/codeo:doctor` and no longer mentions the meta output, so it meets criterion 1 as it stands and is not edited.
- **`docs/container-templates.md` has the `containers` line three times, not once.** Lines 48 and 128 say "in its `containers` line", and the `newer` bullet at 132 says "the line stays `ok`", "the line names", "the line adds". All become "check" or "message"; the quoted message texts stay as they are.
- **`doctor.sh`'s plain `ok` and `fail` lines stay "lines".** `docs/setting-up.md:71`, `:112` and `docs/troubleshooting.md:86` describe the script without `--markdown`, which does print lines.
- **A third comment in `scripts/inflight.sh`.** Line 276, "no line, no pull request yet", is wrong for the same reason as the header at 19-21, so the plan corrects both.
- **The plain-bash rule names directories.** `CONTRIBUTING.md` will list what the rule covers (`scripts/`, `lib/`, `hooks/`, `tools/`, `tests/`, `templates/`, `.devcontainer/`, `.sbx/`, `install.sh`) and say `examples/` is outside it.
- **A `changelog.d/257.md` fragment is written**, as #256 did for its docs.
- **No test pins any of the changed phrases** (searched `tests/` for each). No test changes.
- **`.devcontainer/README.md` is not a managed template** (not in `templates/containers.manifest`), so no revision stamp moves.
- **Shape:** one plan under `docs/plans/`, no reference doc. `plan-shape`, `proof-of-done` and `wiki-rules` have no overlay (exit 3). The `engineering` plugin's skills were not needed: no component, data flow or technology choice.
- **Other workflows:** #262, #263 and #264 are in flight (kbajpai, each at `init`, no footprint yet, nothing changed). Nothing to compare until they plan. No exclusive resource: nothing under `skills/**` or `tests/*-skill.test.sh` is touched.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-03 — no question raised, draft written to plan-draft.md for review · cost: codeo 1.0.14 · 3m · fable-5-2 89k in + 1M cached / 16k out
