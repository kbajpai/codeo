# Issue #463 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/463 |
| Branch | `feat/463-make-clock-performance-token-output` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 done: the code meets the criteria; documentation under `docs/` that the plan never named is now untrue. Routed back to `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-17 — `overlap.sh --outside 463` printed nothing; `overlap.sh 463` printed nothing (the #455 and #457 overlaps were answered in `plan.md` Q4 and `implement.md` Q1). No role-check refusal; `lock.sh verify` exited 0. The project has no `invariants-extra` or `wiki-rules` overlay (exit 3), no shared environment and no invariants file.

## Outcome

### Round 1 — 2026-12-17

Graded base: f9532ee2e10b34de6b7c319687da61f07f1d9b47

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. Diff scope: 27 files, +1017 −192 (`git diff origin/main...HEAD --stat`).

#### Commands and output

- `scope.sh origin/main HEAD`: `suite.shell=true` (plus the note that `.codeo/463/*` and `changelog.d/463.md` are unclassified paths); no `deploy=` line, no environment configured.
- Build: suite `shell` has `build: "true"`; ran it, exit 0.
- Test: `bash tests/run.sh` (the whole suite), exit 1, one failing file: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` in `review.test.sh`. The same case fails identically on a clean `origin/main` worktree (`== review` … `1 case(s) failed`), so it is not this change's. Every other file passed, `clock.test.sh` and `clock-skills.test.sh` included.
- `bash tools/shellcheck.sh`: exit 0.
- `overlap.sh --outside 463`: no paths, exit 0. The plan is a first round, so a path would not have blocked.

#### Acceptance criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `clock.chat`, `clock.comment`, `clock.stepTokens` with defaults; registered in `lib/config-keys.tsv` and `docs/configuration.md`; invalid values fail with a `clock.sh:` line | `scripts/clock.sh` `clock_settings`; `lib/config-keys.tsv`, `docs/configuration.md` rows; `tests/clock.test.sh` invalid-settings loops; reviewer probes of `5`, `null`, `["off"]`, malformed JSON, `"clock": null` | met |
| 2 | `clock.sh table` compact 4-line table; `❓ Unmeasured` only when present; per-model tokens only with `stepTokens`; empty unless `step` or `--force`; recording unchanged | `tests/clock.test.sh` table cases and fixtures `table-known.md`, `table-unmeasured.md`; "snap ignores a bad config"; `lib/clock.jq` and `usage.sh` absent from the diff | met |
| 3 | `run --comment` `<details>` per-model Tokens table; agy and agy-only lines; no All models row on one model; omitted without tokens; `compare` intact | `tests/clock.test.sh` `run` cases, fixtures `run-ok.md`, `run-ok-details.md`; `compare` test on a new record; reviewer probes | met |
| 4 | `/codeo:close` honours `clock.chat` and `clock.comment` | `skills/close/SKILL.md` guarded post `if [[ -s "$BODY" ]]` and `run --chat` at its three ends; pins in `tests/clock-skills.test.sh`; gating in `clock.sh run --chat/--comment` | met |
| 5 | Docs, skills and tests updated; `bash tests/run.sh` and `bash tools/shellcheck.sh` pass | shellcheck exit 0; the suite is red only on `review.test.sh` (fails on `origin/main` too); `docs/skills.md` was not updated and now says something untrue (F1) | not met — `docs/skills.md` is stale; the one red test file is not this change's |

#### Documentation check

`docs/clock.md`, `docs/configuration.md`, `docs/handoff.md` and `docs/first-workflow.md` describe the new behaviour. Pages that still describe the old behaviour: `docs/skills.md` (F1), the benchmark recipe (F2) and `docs/first-workflow.md:118` (F4). The plan named four pages and never named `docs/skills.md` or `docs/benchmark-issue.md`.

#### Review

Independent code review by Claude (opus, `QC review:` dispatch), given the acceptance criteria and the diff only. It found no Critical issue and said the code meets every criterion in its probes. Its Important and Minor findings are F1-F6 below.

#### Findings

- **F1 — blocking — `/codeo:plan`'s.** `docs/skills.md:83, 121, 158, 193` say init, plan, implement and qc print "the time and token tables" above the closing block, and `docs/skills.md:231` says close prints "the clock tables … on every exit" and "posts the workflow total as one comment on the issue". Under the default `clock.chat: summary` no step table prints and the two tables no longer exist as two, and with `clock.comment: off` close posts nothing. The code does what the plan says; the plan's footprint and documentation tasks omitted this page, which describes the changed behaviour (implement noted the gap at its outcome). Only a new plan round can add the page to `files:`. Because `docs/skills.md` is in #457's footprint too, the new round must raise that overlap.
- **F2 — non-blocking — `/codeo:plan`'s for `docs/benchmark-issue.md:26`, `/codeo:implement`'s for `docs/clock.md:242`.** Both say the benchmark run posts its record; with `clock.comment: off` it posts nothing and `compare` skips the issue. The recipe should say to keep `clock.comment` at `summary` or to post `run --comment --force` by hand.
- **F3 — non-blocking — `/codeo:implement`'s.** Leftover unconditional "print the tables" in the question and overlap stops of `skills/close/SKILL.md` (~359), `skills/plan`, `skills/implement`, `skills/qc`, `skills/init`; it contradicts the new conditional sentence just before it.
- **F4 — non-blocking — `/codeo:implement`'s.** `docs/first-workflow.md:118` says close "prints the workflow summary once" without "unless `clock.chat` is `off`".
- **F5 — non-blocking — `/codeo:implement`'s.** The `clock.comment` row of `docs/configuration.md` (~104) gives no error text, unlike the `clock.chat` and `clock.stepTokens` rows.
- **F6 — non-blocking — `/codeo:implement`'s.** With `stepTokens` true and a snapshot whose `tokens` is `[]`, `clock.sh table` prints a token table header with no rows; `snap` always emits an `all` row, so it should not arise in practice.

The suite's red `review.test.sh` case is not a finding: it is outside this diff and fails on the base.

**Verdict: back to `/codeo:plan`.**

## Log
- 2026-12-17 — round 1: back to /codeo:plan (F1 docs/skills.md) · cost: codeo 1.2.0 · 13m · opus-5-5 282k in + 3.9M cached / 18k out · sonnet-5-5 169k in + 952k cached / 5k out · time: model 4m32s · tools 8m12s · network 0m01s · engineer 0m00s · idle 0m00s · wall 12m45s · on linux-x86_64
