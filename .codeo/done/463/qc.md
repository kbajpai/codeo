# Issue #463 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/463 |
| Branch | `feat/463-make-clock-performance-token-output` |
| Updated | 2026-12-17 |

## Where this stands

Round 3 clear: F7 is fixed and no blocking finding remains. Three non-blocking items are recorded (F11, F12 for a later implement round if wanted; F13 for `/codeo:triage`). Next: `/codeo:close`.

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

### Round 2 — 2026-12-17

Graded base: f9532ee2e10b34de6b7c319687da61f07f1d9b47

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. Diff scope: 30 files, +1237 −205 (`git diff origin/main...HEAD --stat`). Under review: `implement.md` round 2 (`a099da8`..`68d7c95`) on top of round 1.

#### Commands and output

- `overlap.sh 463`: nothing, exit 0. `overlap.sh --outside 463`: nothing, exit 0 (the footprint now holds `docs/skills.md` and `docs/benchmark-issue.md`; the plan has a round 2, so a path would have blocked).
- `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line, no environment configured.
- Build: suite `shell` has `build: "true"`; ran it, exit 0.
- Test: `bash tests/run.sh` (the whole suite), exit 1, one failing file: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` in `review.test.sh`. It fails identically on a clean `origin/main` (checked in round 1), so it is not this change's. Every other file passed, `clock`, `clock-skills`, `pipefail-safe` and `inventory-pin` included.
- `bash tools/shellcheck.sh`: exit 0.

#### Acceptance criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | The three keys, defaults, registered in `lib/config-keys.tsv` and `docs/configuration.md`, invalid values fail with `clock.sh:` | `clock_settings` in `scripts/clock.sh`; `tests/clock.test.sh` invalid-settings loops; reviewer probes of malformed, mistyped, null and array values, `--force` never skipping validation | met |
| 2 | `clock.sh table` compact 4-line table; `❓ Unmeasured` only when present; per-model tokens only with `stepTokens`; silent unless `step` or `--force`; recording untouched | `tests/clock.test.sh` table cases, fixtures `table-known.md`, `table-unmeasured.md`, new `clock_table_stepTokens_no_rows`; `log` ran with `clock.chat` set to an invalid value and still wrote the time part | met |
| 3 | `run --comment` `<details>` per-model Tokens table, agy rows and agy-only lines, no All models on one model, omitted without tokens, `compare` intact | `tests/clock.test.sh` `run` cases and fixtures `run-ok.md`, `run-ok-details.md`; reviewer probe with a mixed Claude/agy/unclocked-agy dossier (total 105k, agy-only line counted, mixed line excluded) | met |
| 4 | `/codeo:close` honours `clock.chat` and `clock.comment` | `skills/close/SKILL.md`: guarded post `if [[ -s "$BODY" ]]` and `run --chat` at the merged, stash and abandon ends; pins in `tests/clock-skills.test.sh`; gating in `clock.sh run --chat/--comment` | met |
| 5 | Docs, skills and both clock tests updated; `bash tests/run.sh` and `bash tools/shellcheck.sh` pass | shellcheck exit 0; the named files are updated and `docs/skills.md` is now correct; the suite is red only on `review.test.sh` (fails on `origin/main` too); `docs/skills-inventory.md:212` still says close always posts the total (F7) | not met — the suite is not green, though its one failure is not this change's, and one stale page remains (F7) |

#### Documentation check

Round 1's findings F1-F6 are fixed and read true against the code: `docs/skills.md`, `docs/benchmark-issue.md`, `docs/clock.md` benchmark section, `docs/first-workflow.md`, the `clock.comment` row, the five skills' question stops, and the empty token list. `docs/handoff.md` was fixed in `68d7c95`. One page still describes the old behaviour: `docs/skills-inventory.md:212` (F7). The plan named neither `docs/skills-inventory.md` nor its pin `tests/fixtures/skills-inventory.rules.sha256` (rewritten by `bash tests/inventory.test.sh --update`).

#### Review

Independent code review by Claude (opus, `QC review:` dispatch), given the acceptance criteria and the diff only. No Critical issue; it found the code meeting every criterion under its probes and reported F7 as Important and F8-F10 as Minor.

#### Findings

- F1-F6 (blocking in round 1, F1 only) — fixed by `a099da8`, `1fb7d06`, `5396c99`, `68d7c95`.
- **F7 — blocking — `/codeo:plan`'s.** `docs/skills-inventory.md:212` ([close-20]) says the workflow total is posted once, with `github.sh issue comment`, at each of close's three ends. Under `clock.comment: off` nothing is posted, and the rule says nothing about the chat summary (`run --chat`) that close now prints at each end unless `clock.chat` is `off`. The inventory is the rule index read against `SKILL.md`. The code does what the plan says; the plan never named the page. A fix rewords [close-20] and re-pins with `bash tests/inventory.test.sh --update`, which edits `docs/skills-inventory.md` and `tests/fixtures/skills-inventory.rules.sha256`. Both are outside the footprint, and after a plan round 2 an edit outside it fails `qc-verdict`, so only a new plan round can add them.
- **F8 — non-blocking — `/codeo:implement`'s.** `docs/clock.md:60` (The settings) says `table`, `run --chat` and `run --comment` "print nothing when their key says off"; `table` also prints nothing under the default `summary`, which the settings table above and "The step tables" state correctly.
- **F9 — non-blocking — `/codeo:implement`'s.** `clock.sh log` and `table` now die with a usage line on an extra argument, which they ignored before (`scripts/clock.sh` ~340-351, confirmed against the base revision). Nothing in the skills passes extras. The changelog entry does not mention it.
- **F10 — non-blocking — `/codeo:implement`'s.** An empty or blank `.codeo/config.json` is treated as the defaults while other malformed files fail with "invalid JSON"; `docs/clock.md` does not say so.

The suite's red `review.test.sh` case is not a finding: it is outside this diff and fails on the base.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2026-12-17

Graded base: 58da6c36877cdaa11c7dc2f5158a8fe1a25a67e3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0 (implement round 3 had already merged the one new `origin/main` commit, which changed only a `review.agy.repoContext` row of `docs/configuration.md`; the three `clock.*` rows are intact). Diff scope: 32 files, +1391 −206 (`git diff origin/main...HEAD --stat`). Under review: `implement.md` round 3 (`ec46f84`, `bece954`, `ed89b5f`) on top of rounds 1 and 2.

#### Commands and output

- `overlap.sh 463`: nothing, exit 0. `overlap.sh --outside 463`: nothing, exit 0 (the footprint now holds `docs/skills-inventory.md` and its pin).
- `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line, no environment configured.
- Build: suite `shell` has `build: "true"`; ran it, exit 0.
- Test: `bash tests/run.sh` (the whole suite), exit 1, one failing file: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` in `review.test.sh`. In this pass I ran `bash tests/run.sh review` in a clean `origin/main` worktree: the same case fails there with the same line, so it is not this change's. Every other file passed, `clock`, `clock-skills`, `inventory`, `inventory-pin`, `release` and `pipefail-safe` included.
- `bash tools/shellcheck.sh`: exit 0.

#### Acceptance criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | The three keys, defaults, registered in `lib/config-keys.tsv` and `docs/configuration.md`, invalid values fail with `clock.sh:` | `clock_settings` in `scripts/clock.sh`; `tests/clock.test.sh` invalid-settings loops and `clock_settings_empty_config_is_defaults`; reviewer probes of mistyped values, with and without `--force` | met |
| 2 | `clock.sh table` compact 4-line table; `❓ Unmeasured` only when present; per-model tokens only with `stepTokens`; silent unless `step` or `--force`; recording untouched | `tests/clock.test.sh` table cases and fixtures; `log` still prints its time part when `stepTokens` is invalid; one degenerate output remains (F11, non-blocking) | met |
| 3 | `run --comment` `<details>` per-model Tokens table, agy rows and agy-only lines, no All models on one model, omitted without tokens, `compare` intact | `tests/clock.test.sh` `run` cases, fixtures `run-ok.md`, `run-ok-details.md`; reviewer probe with Claude, agy and an agy-only line; `compare --file` reads the new record | met |
| 4 | `/codeo:close` honours `clock.chat` and `clock.comment` | `skills/close/SKILL.md` at the merged, stash and abandon ends (guarded post `[[ -s "$BODY" ]]`, then `run --chat`); `docs/skills-inventory.md` [close-20] now says the same; pins in `tests/clock-skills.test.sh` | met |
| 5 | Docs, skills and both clock tests updated; `bash tests/run.sh` and `bash tools/shellcheck.sh` pass | shellcheck exit 0; every named file updated, and no page found that still says close always posts or that steps print "the tables"; the suite is red only on the `review.test.sh` case that fails identically on a clean `origin/main` | met — with that one caveat: the whole suite is not literally green, and the single failure is outside this change |

#### Documentation check

Round 2's F7 is fixed and reads true: `docs/skills-inventory.md` [close-20] matches `skills/close/SKILL.md` at all three ends (checked against lines ~632, ~819 and ~871), its pin was rewritten by `bash tests/inventory.test.sh --update` and the inventory tests pass. F8 (`docs/clock.md` table gate sentence), F10 (empty config is the defaults, with both error texts) and F9 (changelog bullet on the extra-argument usage error) are in. The reviewer swept `docs/`, `README.md` and `docs/skills-inventory.md` for "always posts" and "the tables" statements and found none; `docs/dossier.md:296` and the benchmark recipe lines are true as written. The one documentation matter left is the changelog header pair (F13).

#### Review

Independent code review by Claude (opus, `QC review:` dispatch), given the acceptance criteria and the diff only. No Critical and no Important issue; it found the five criteria behaving as stated under its probes, and reported three Minor items. I reproduced each of the three.

#### Findings

- F1-F6 (F1 blocking in round 1) — fixed in round 2; F7 (blocking in round 2) — fixed by `ec46f84`; F8, F9, F10 (non-blocking in round 2) — fixed by `bece954`.
- **F11 — non-blocking — `/codeo:implement`'s.** `scripts/clock.sh` ~395-398 (the `table` token block) drops the All models row only when there is exactly one model row. A real snapshot always carries an `all` row (`lib/clock.jq` appends it unconditionally), so with `stepTokens` true and no recorded model tokens `table` prints a header and a lone `**All models** | 0 | 0 | 0 | 0` row. Reproduced: a snapshot whose only token entry is the all row prints exactly that. This contradicts `docs/clock.md` ("the All models row appears only when there is more than one row") and the intent of round 1's F6, whose test used `tokens = []`, which a real snapshot never has. The fix is to print the table only when at least one non-all row exists, and a test with the `all`-only shape.
- **F12 — non-blocking — `/codeo:implement`'s.** `scripts/clock.sh` ~271-287: the comment's Tokens-by-model block is skipped only when the record has no `models` key, so a run whose counted Log groups are all `0 in + 0 cached / 0 out` posts a block of zero rows, where the criterion says to omit the block when there are no tokens. Unlikely in practice.
- **F13 — non-blocking — owned by neither skill, for `/codeo:triage`.** Both `changelog.d/455.md` (on `main`) and `changelog.d/463.md` now say `Config schema: unchanged` and `Shared state: unchanged` / a real value. Assembled in a scratch copy, they give `Config schema: unchanged` with no schema number, and `Shared state: unchanged; the clock comment record gains …`, which contradicts itself; the reviewer reports that a later `assemble` then refuses with `cannot read Config schema from CHANGELOG.md`. The cause is the bare `unchanged` in #455's fragment, which is not this change's and is outside its footprint; earlier releases wrote `1 (adds the optional … keys; a config without them is unchanged)`. This branch matches #455 because the release check refuses fragments that disagree.

Pre-existing and not a finding: the `review.test.sh` case above.

**Verdict: clear — forward to `/codeo:close`.**

## Log
- 2026-12-17 — round 1: back to /codeo:plan (F1 docs/skills.md) · cost: codeo 1.2.0 · 13m · opus-5-5 282k in + 3.9M cached / 18k out · sonnet-5-5 169k in + 952k cached / 5k out · time: model 4m32s · tools 8m12s · network 0m01s · engineer 0m00s · idle 0m00s · wall 12m45s · on linux-x86_64
- 2026-12-17 — round 2: back to /codeo:plan (F7 docs/skills-inventory.md) · cost: codeo 1.2.0 · 27m · opus-5-5 429k in + 3.3M cached / 19k out · sonnet-5-5 38k in + 5.8M cached / 8k out · time: model 12m35s · tools 14m28s · network 0m00s · engineer 0m00s · idle 0m00s · wall 27m03s · on linux-x86_64
- 2026-12-17 — round 3: clear — forward to /codeo:close (F11-F13 non-blocking) · cost: codeo 1.2.0 · 17m · opus-5-5 379k in + 4.3M cached / 20k out · sonnet-5-5 36k in + 1.6M cached / 7k out · time: model 11m17s · tools 5m29s · network 0m00s · engineer 0m00s · idle 0m00s · wall 16m46s · on linux-x86_64
