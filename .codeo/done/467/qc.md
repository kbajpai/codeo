# Issue #467 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/467 |
| Branch | `feat/467-release-v1-3-0-main` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Round 2: the round-1 blocking findings F1-F3 are fixed (`976fefe`); no blocking finding remains. Verdict clear, forward to `/codeo:close`.

## Questions

None.

## Notes

- Non-blocking findings F4-F9 are recorded in round 1; F4-F6 sit in the same paragraph as F2 and are cheapest fixed with it.
- `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails in this container only (the `rm` here is a harness wrapper; `ci` on `main` is green). Not a finding against this change.

## Outcome

### Round 1 — 2026-12-17

Graded base: fd34853748cde56f09db0263c87445808bd427c0

**Scope.** `sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`. `overlap.sh 467`: nothing printed (exit 0); `overlap.sh --outside 467`: nothing printed. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/467/*.md`, `changelog.d/455.md`, `456.md`, `457.md`, `463.md`). Diff: 16 files, 466 insertions, 19 deletions (fragments, `tests/clock-skills.test.sh`, six docs pages, the plan, dossiers). No `deploy=` line: no environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`: `1 case(s) failed`, `failed: review.test.sh`, the only line `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]` (the container's `rm` wrapper; see Notes). Everything else passes, `doctor.test.sh`, `clock-skills.test.sh`, `changelog.test.sh`, `readme.test.sh`, `links.test.sh`, `review-docs.test.sh` included. A scratch assemble of the fragments (`tools/changelog.sh assemble v1.3.0 2026-12-17`) gives a section opening `Config schema: 1 (adds the optional gate.* and clock.* keys; a config without them is unchanged)`, then a `Shared state:` line with no `unchanged`, then `Safe to bump mid-workflow: yes, with a step: …`. Implementation's rehearsal (`implement.md`) ran `prepare v1.3.0` on this tip: exit 0, `SHA256SUMS` all `OK`.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #456 merged and closed before the release PR opens | met | `gh issue view 456`: `CLOSED 2026-12-17T15:13:25Z`; `gh pr view 468`: `MERGED 2026-12-17T15:13:24Z`; no release PR exists yet |
| 2 | Version confirmed against the merged fragments | met | `plan.md` Notes and the plan's Global Constraints: four enhancement fragments, no breaking change, v1.3.0 |
| 3 | `bash tools/pins.sh check` passes | not yet checkable — plan Task 9, after this branch merges | |
| 4 | `release/v1.3.0` PR merged with the listed contents | not yet checkable — plan Tasks 9-10; this branch makes the assembled section and the release-commit suite right (scratch assemble and implement's dry run above) | |
| 5 | `README.md` and `docs/` match what v1.3.0 does | not met | F1, F2, F3 below (`docs/review-engine.md`, `docs/configuration.md`); README checked: no stale clock, gate or private-repo text |
| 6 | `publish` completes | not yet checkable — engineer's action after the merge (Task 11) | |
| 7 | tag `v1.3.0` on the release commit | not yet checkable — Task 12 | |
| 8 | `gh release view v1.3.0` | not yet checkable — Task 12 | |
| 9 | installed command and plugin report 1.3.0 | not yet checkable — Task 13 | |

**Documentation.** The pages the plan names are all touched: `docs/setting-up.md` ("Eight more checks", the `gate` row, the ruleset note; counts verified: 21 + 8 doctor rows, `ruleset` plus six), `docs/troubleshooting.md` (29 entries, counted by command), `docs/review-engine.md`, `docs/gate.md`, `docs/configuration.md`, `docs/skills.md`. No added line carries an issue number, "now" or "no longer". Three statements on them are untrue: F1-F3.

**Footprint.** No path outside it.

**Findings.**

- **F1 — blocking — `/codeo:implement`'s.** `docs/review-engine.md:56` says "a project's config cannot set it for the gatekeeper". `scripts/gate.sh:47-63` reads `gate.prReview` from the `.codeo/config.json` of the checkout the gatekeeper was started in, which is the project's own committed config; what the gate refuses is the *pull request's* config (`gate.sh:676-698`, `docs/gate.md` "What runs from where"). The sentence tells a reader the project config cannot turn on unattended uploads to Google, when that is where the key lives. Fix: say a pull request's own `.codeo/config.json` cannot set it, because the gate reads only the config of the checkout it was started in. `source: claude`
- **F2 — blocking — `/codeo:implement`'s.** `docs/review-engine.md:152` ("Consent and cost") still says the findings are "a question for the engineer, not a veto", beside the added `gate.prReview` sentence; under `gate.prReview: required` a validated blocking finding fails the pull request (exit 1, `docs/gate.md` "The agy review"). Fix: qualify it (`not a veto, except under gate.prReview: required, where a validated blocking finding fails the pull request in codeo gate`). `source: claude`
- **F3 — blocking — `/codeo:implement`'s.** `docs/configuration.md:102` (the `gate.mode` row, which Task 7 touched) says `/codeo:doctor` "prints its `gate` row only for `local`"; `scripts/doctor.sh:877-880` also prints a `fail gate` row for any other value but `github` or `local`, as `docs/gate.md` and `docs/troubleshooting.md` say. Fix: "prints its `gate` row for `local`, and a `fail` row for any value other than `github` or `local`". No test pins this sentence. `source: claude`
- F4 — non-blocking — `/codeo:implement`'s. `docs/review-engine.md:152`: "on every queued pull request" overstates; `review_pr` runs last, after the other gate checks pass (`gate.sh:726`): "on every queued pull request that passes the other checks". `source: claude`
- F5 — non-blocking — `/codeo:implement`'s. Same paragraph: `manifest pr` "is the step before `run pr`" holds for the engineer's own run, not for the gate (no manifest step). Scope the sentence. `source: claude`
- F6 — non-blocking — `/codeo:implement`'s. `docs/review-engine.md:3` still says the cross-cutting review runs "on demand"; it also runs unattended under `gate.prReview`. `source: claude`
- F7 — non-blocking. `changelog.d/455.md` says it "runs once, on demand, and no skill calls it yet"; in the same release `codeo gate` runs it. True (the gate is not a skill) but reads stale; an optional extra clause. `source: claude`
- F8 — non-blocking. `docs/skills.md:377` reads "`gate`, printed only when `gate.mode` is `local`" and then that it fails another value; the first phrase is pinned by `tests/doctor.test.sh:2304`, which is why it stays. Loosening the pin is later work, not this change's. `source: claude`
- F9 — non-blocking. `changelog.d/457.md` line 1 credits `clock.*` keys to #457's fragment (they are #463's); the assembled section has one schema line, so no effect. `source: claude`

#### Review

Independent review: one Opus reviewer (`QC review:`), given the acceptance criteria verbatim and the diff, not the implementer's account. Its verdict: "Ready to merge? With fixes"; strengths it named: the assembled changelog header, the `clock-skills` fallback (not vacuous: `CHANGELOG.md` has no `extra argument` until the #463 bullet is assembled in), and the doc counts matching `doctor.sh`. I re-checked F1-F3 against `gate.sh`, `doctor.sh` and `docs/gate.md` before classifying them.

**Routing.** The change builds, the suite is green apart from the container-only case, and the changelog and test work are right. Three documentation statements the change wrote or kept are untrue (F1-F3), which fails criterion 5; they are the code-side wording, not a plan error.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-17

Graded base: fd34853748cde56f09db0263c87445808bd427c0

(send-back answer: `implement.md` round 2 for round 1's F1-F6; graded tree `76d750b`.)

**Scope.** `sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`. `overlap.sh 467` and `overlap.sh --outside 467`: nothing printed (exit 0). `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers and `changelog.d/455.md`, `456.md`, `457.md`, `463.md`). Diff: 17 files, 560 insertions, 21 deletions. No environment is configured, so no `deploy=` line.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`: `failed: doctor.test.sh review.test.sh`. `review.test.sh` is the container-only case from round 1 (`run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`: the harness `rm` wrapper; `ci` on `main` is green). `doctor.test.sh` failed one case in the full run, `FAIL: plain output differs with slow reads: 19c19` — `ok git-identity` expected, `fail git-identity: user.name is not set …` read. Root cause (Phase 1 only): the `git-identity` row reads the global git config, which was being rewritten at that moment by a concurrent process (the review subagent and the suite ran side by side in this container; the same `could not lock config file … File exists` collision appeared in an earlier concurrent run). `bash tests/doctor.test.sh` run alone ends `all cases passed`. Not a finding against this change: no line of the diff touches doctor, its tests, or git identity. A scratch assemble of the fragments gives a v1.3.0 section opening `Config schema: 1 (adds the optional gate.* and clock.* keys; a config without them is unchanged)`, with no `unchanged` in `Shared state:`. The reviewer's own simulated release (assemble, then the tests that read the changelog: `clock-skills`, `meta-skill`, `quickstart`, `live-signal`) passed with the fragments deleted.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #456 merged and closed before the release PR opens | met | `gh issue view 456`: `CLOSED 2026-12-17T15:13:25Z`; PR #468 `MERGED 2026-12-17T15:13:24Z`; `gh pr list --head release/v1.3.0` prints 0 |
| 2 | Version confirmed against the merged fragments | met | `plan.md` Notes and the plan's Global Constraints: four enhancement fragments, no breaking change, v1.3.0 |
| 3 | `bash tools/pins.sh check` passes | not yet checkable — plan Task 9, after this branch merges | |
| 4 | `release/v1.3.0` PR merged with the listed contents | not yet checkable — plan Tasks 9-10; this branch makes the assembled section and the release-commit suite right (assemble above, `clock-skills` fallback, implement's dry run) | |
| 5 | `README.md` and `docs/` match what v1.3.0 does | met | the round 1 findings F1-F3 are fixed and the reviewer checked each statement against `gate.sh`, `doctor.sh` and `tools/changelog.sh`: "Eight more checks" (8 conditional rows), "(29 entries)", seven `ruleset` rows, when the `gate` row prints, which config `gate.prReview` reads, `advisory` versus `required`; `readme`, `links`, `review-docs`, `doctor` tests pass; README has nothing stale |
| 6 | `publish` completes | not yet checkable — engineer's action after the merge (Task 11) | |
| 7 | tag `v1.3.0` on the release commit | not yet checkable — Task 12 | |
| 8 | `gh release view v1.3.0` | not yet checkable — Task 12 | |
| 9 | installed command and plugin report 1.3.0 | not yet checkable — Task 13 | |

**Documentation.** All six pages the plan names are touched and say what the code does; no added line carries an issue number, "now" or "no longer" (`grep` over the diff's added lines: 0). Counts re-verified by the reviewer against `doctor.sh`.

**Footprint.** No path outside it.

**Findings.**

- F1 (blocking in round 1) — fixed by 976fefe. F2 (blocking in round 1) — fixed by 976fefe. F3 (blocking in round 1) — fixed by 976fefe.
- F4-F6 (non-blocking in round 1) — fixed by 976fefe.
- F7 (non-blocking), F8 (non-blocking), F9 (non-blocking) — unchanged from round 1.
- F10 — non-blocking — `/codeo:implement`'s. `docs/review-engine.md:56`: the paragraph opens "Only the engineer's words in the invocation turn agy on" and its next sentence names `gate.prReview` as the one configuration key that runs agy unattended. The opening is about a skill's invocation and the exception is stated as an exception, but a literal read sees two claims; scoping the opener ("In a skill, only …") would remove it. `source: claude`
- F11 — non-blocking — `/codeo:implement`'s. `docs/gate.md:85`: "any other invalid `gate.mode` value (any value but `github` or `local`)" — "other invalid" reads as if `local` were invalid; "for any value but `github` or `local`". `source: claude`
- F12 — non-blocking, pre-existing. An empty-string `gate.mode` makes `doctor.sh` print no `gate` row (`doctor.sh:196,877`); the docs' "any value other than `github` or `local`" is true for every non-empty value. `source: claude`

#### Review

Independent review: one Opus reviewer (`QC review:`), given the acceptance criteria and the diff, not the implementer's account. Its verdict: "Ready to merge? With fixes", the one fix being F10, which I classify non-blocking because the sentence is scoped to an invocation and names its exception; it opened no defect against the code, the tests, the counts or the changelog. A non-blocking finding is recorded and never sends the change back on its own (step 7). I re-ran the checks behind each statement it confirmed (the assemble, the criterion 1 commands, the diff grep) rather than taking them on its word.

**Routing.** The change builds, the full suite is green apart from the container-only `review.test.sh` case and one `doctor.test.sh` case that fails only while the global git config is being rewritten and passes alone, the changelog assembles correctly, and every blocking finding from round 1 is fixed.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-17 — qc round 1: back to implement (F1-F3 blocking) · cost: codeo 1.2.0 · 11m · opus-5-5 341k in + 3.1M cached / 15k out · sonnet-5-5 41k in + 1M cached / 5k out · time: model 2m48s · tools 7m45s · network 0m03s · engineer 0m00s · idle 0m00s · wall 10m36s · on linux-x86_64
- 2026-12-17 — qc round 2: clear · cost: codeo 1.2.0 · 18m · opus-5-5 412k in + 3.3M cached / 18k out · sonnet-5-5 33k in + 1.3M cached / 5k out · time: model 11m00s · tools 7m04s · network 0m02s · engineer 0m00s · idle 0m00s · wall 18m06s · on linux-x86_64
