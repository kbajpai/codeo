# Issue #463 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/463 |
| Branch | `feat/463-make-clock-performance-token-output` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Branch `feat/463-make-clock-performance-token-output` cut off `main` at `f9532ee2e10b34de6b7c319687da61f07f1d9b47`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-17 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/463 — Make clock performance/token output configurable and move the per-model token table to the close summary |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/463-make-clock-performance-token-output` off `main` at `f9532ee` |
| Board | Ready → In progress |

**Problem.** Every workflow step prints about 20 lines of Markdown tables in chat (a 6-row vertical Performance table with progress bars plus a multi-row Tokens table), which clutters every turn and question stop. `/codeo:close`'s GitHub issue comment (`clock.sh run <N> --comment`) shows only one total token figure per step, though the dossiers' `## Log` lines already hold the per-model breakdown. The issue adds three optional config keys: `clock.chat` (`off` | `summary` | `step`, default `summary`), `clock.comment` (`off` | `summary`, default `summary`) and `clock.stepTokens` (boolean, default `false`). `clock.sh table` becomes a compact 4-line horizontal table, shown per step only when `clock.chat` is `step`, with `--force` for manual use. `clock.sh run <N>` / `--comment` gains a collapsible `<details>` per-model Tokens table aggregated from the counted `## Log` entries, including `agy` rows. `/codeo:close` respects both keys, while `clock.sh snap` and the `## Log` lines always record full data.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `.codeo/config.json` supports `clock.chat` (`off` | `summary` | `step`, default `summary`), `clock.comment` (`off` | `summary`, default `summary`), and `clock.stepTokens` (boolean, default `false`); keys are registered in `lib/config-keys.tsv` and `docs/configuration.md`, and invalid values fail cleanly with a `clock.sh:` error.
- [ ] `clock.sh table` renders the 4-line horizontal bucket table (with `❓ Unmeasured` only when present, and per-model Tokens only when `clock.stepTokens` is `true`), prints nothing when `clock.chat` is `off` or `summary` unless `--force` is passed, and never alters dossier `## Log` recording.
- [ ] `clock.sh run <N> --comment` includes a collapsible `<details>` per-model Tokens table aggregated from counted `## Log` entries (including `agy` rows and `agy`-only lines, omitting **All models** on single-model runs and omitting the block when there are no tokens), while keeping `clock.sh compare` compatibility intact.
- [ ] `/codeo:close` respects `clock.chat` (printing the workflow summary in chat for `summary`/`step` and skipping it for `off`) and `clock.comment` (posting the issue comment for `summary` and skipping it for `off`).
- [ ] `docs/clock.md`, `docs/configuration.md`, `skills/*/SKILL.md`, `tests/clock.test.sh`, and `tests/clock-skills.test.sh` are updated, and `bash tests/run.sh` + `bash tools/shellcheck.sh` pass.

**Out of scope.** Posting per-step clock comments on GitHub issues (`clock.comment: "step"`); changing `clock.sh snap` bucket math, the `usage.sh` Log line format, or adding money/pricing figures; splitting main vs. subagent counts in the close summary (dossier `## Log` lines already group by model).

**Open at intake.** None. The issue notes that `clock.comment: "off"` excludes an issue from `clock.sh compare` without `--file`; it is to be documented in `docs/clock.md`, and open clock follow-ups #393 and #451 are affected by it.

**Footprint note (for `/codeo:plan`).** #455, #456 and #457 are in flight (all at init, no footprint yet). The issue touches `scripts/clock.sh`, `lib/clock.jq`, `lib/config-keys.tsv`, `docs/clock.md`, `docs/configuration.md`, `skills/*/SKILL.md` and the clock tests; #456 and #457 also touch `scripts/doctor.sh` and docs, so `/codeo:plan` checks overlap through `overlap.sh`. The skills' clock tail in every `skills/*/SKILL.md` is shared ground with any other issue that edits those files.

## Log

- 2026-12-17 — initialized: branch feat/463-make-clock-performance-token-output off main at f9532ee · cost: codeo 1.2.0 · 0m · sonnet-5-5 20k in + 443k cached / 999 out  · time: model 0m06s · tools 0m01s · network 0m10s · engineer 0m00s · idle 0m00s · wall 0m17s · on linux-x86_64
