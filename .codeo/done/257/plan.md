# Issue #257 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/257 |
| Branch | `docs/257-correct-wording-leftovers-239-243` |
| Updated | 2026-12-03 |

## Where this stands

Round 1. The engineer approved the plan on 2026-12-03 and it is saved at `docs/plans/2026-12-03-correct-wording-leftovers-257.md`, unstaged. No question was raised. Next: `/codeo:implement`.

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

**Plan:** `docs/plans/2026-12-03-correct-wording-leftovers-257.md`, approved by the engineer 2026-12-03, left unstaged. Shape: one plan under `docs/plans/`, no reference doc (five wording corrections in five tasks, the last the changelog fragment and the full suite).

**Decisions.**
- No question was needed: the code settles what each sentence must say.
- The doctor sentence is corrected at `docs/troubleshooting.md:7`, where #261 moved it; `README.md` already says "check" and is not edited.
- `docs/container-templates.md` changes at three places (lines 48, 128, 132); `doctor.sh`'s plain `ok`/`fail` "lines" stay.
- `scripts/inflight.sh:276` is corrected with the header comment, for the same reason.
- The plain-bash rule in `CONTRIBUTING.md` names the directories it covers and puts `examples/` outside it.
- Rejected: editing `README.md` (nothing wrong there), and any test change (no test pins a changed phrase).

**Documentation moved:** `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `docs/dossier.md`, `docs/handoff.md`, `changelog.d/257.md`. No wiki module, no diagram.

**Intake questions resolved:** none; init left none open.

**Overlap:** `overlap.sh 257` printed nothing; #262, #263 and #264 are at `init` with no footprint. No exclusive resource, no lease taken.

### Footprint

```
files:      docs/troubleshooting.md, docs/container-templates.md, .devcontainer/README.md, CONTRIBUTING.md, scripts/intake.sh, docs/dossier.md, scripts/inflight.sh, docs/handoff.md, changelog.d/257.md, docs/plans/2026-12-03-correct-wording-leftovers-257.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-03 — no question raised, draft written to plan-draft.md for review · cost: codeo 1.0.14 · 3m · fable-5-2 89k in + 1M cached / 16k out
- 2026-12-03 — planned: docs/plans/2026-12-03-correct-wording-leftovers-257.md · cost: codeo 1.0.14 · 9m · fable-5-2 98k in + 1.4M cached / 18k out · sonnet-5-5 97k in + 261k cached / 2k out
