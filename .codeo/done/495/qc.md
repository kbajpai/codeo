# Issue #495 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/495 |
| Branch | `fix/495-stop-doctor-skipping-base-branch` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 is written and the change is clear: the build and the suites pass apart from the known container-only case, every acceptance criterion is met, and the independent review found nothing blocking. Two non-blocking findings are recorded. Nothing is open; the next step is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-19 — no shared environment is configured, so there is no environment block and no lease; no agy cue was given, so the review is Claude's alone and is recorded unlabelled.

## Outcome

### Round 1 — 2026-12-19

Graded base: cdd3cd2e030be8611b3c62b6f3461114416f935e

The branch already contained `origin/main` (`sync-main: the branch already contained origin/main`), so no `Behind:` line. `overlap.sh 495` and `overlap.sh --outside 495` printed nothing.

**Scope.** `scope.sh origin/main HEAD`:
```
scope: suite shell needed for unclassified paths:
  .codeo/495/implement.md
  .codeo/495/init.md
  .codeo/495/issue.md
  .codeo/495/plan.md
  changelog.d/495.md
suite.shell=true
```
Head af70191: 9 non-dossier files changed (`scripts/doctor.sh`, `tests/doctor-3.test.sh`, six pages under `docs/`, `changelog.d/495.md`) besides the plan and the dossiers.

**Build.** `shell` suite, `true`: exit 0.

**Suites.** `bash tests/run.sh` (whole, the diff alters code the criteria depend on): `1 case(s) failed`, `failed: review.test.sh`, the one case `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, the known container-only failure the sixth criterion allows. Every other file passed, `doctor-3.test.sh` and `doctor-cases.test.sh` included.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Committed `github` with a user `local`: the ruleset rows are judged and a missing or weakened ruleset is reported | met | `scripts/doctor.sh` fetch guard and skip both test `gate_repo_mode`; `doctor_gate_user_local_over_a_github_repository` (rulesets read, no skipped line) and `doctor_gate_user_local_over_a_github_repository_reports_a_weak_ruleset` (`fail ruleset` for a missing check, `fail ruleset-base` for a missing rule, `fail ruleset` for none; exit 1) |
| 2 | Committed `local`: the six `ruleset-*` rows unchanged (`not checked`) | met | `doctor_gate_local_skips_the_ruleset_reads` (unchanged) and `doctor_gate_user_github_over_a_local_repository` (user `github` over committed `local`, no ruleset call, seven exact rows, no suffix) |
| 3 | An unusable user file: the ruleset rows follow the committed mode | met | `doctor_gate_user_file_invalid_is_a_gate_fail`, strengthened: all seven rows skipped under committed `local`, `ok ruleset-base` under `github`, one `fail gate` row, no suffix |
| 4 | `docs/gate.md` and `docs/configuration.md` no longer say an effective `local` means nothing server-side protects the base branch | met | the diff replaces both sentences; `doctor_gate_docs_say_the_committed_mode_decides` pins the retired phrases absent |
| 5 | Each case above has a test in the doctor test files | met | the five functions above, all in `tests/doctor-3.test.sh` and listed in `cases=(…)` |
| 6 | `bash tests/run.sh` shows no new failure beyond the known `review.test.sh` case | met | the suite run above |

#### Documentation

Every page that says when `doctor` reads the rulesets was checked against the code: `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md` (the `**gate.**` entry only), `docs/setting-up.md`, `docs/skills.md` and `docs/release-checklist.md` now say the committed `gate.mode` decides, and each page keeps "effective" only for the `gate` row, which still follows it. The plan named exactly these pages and the diff touches each. No page text carries an issue number, "now" or "no longer". `CONTRIBUTING.md:77` ("Under `local`, `/codeo:doctor` does not read the rulesets") is about this repository's committed `local` and stays true. No wiki module and no diagram rules (`overlay.sh qc wiki-rules` exit 3).

#### Review

Independent review on `opus`, given the criteria and the diff only: ready to merge, no Critical or Important issues. It traced every combination of committed and own mode (github, local, absent, other; user local, github, absent, unusable) and found the code correct and each behaviour test failing on the old code.

#### Findings

- **F1 — non-blocking, `/codeo:implement`'s, optional.** `scripts/doctor.sh:674`: the skip reason still reads `not checked, gate.mode is local`, so a person whose own mode is `github` over a committed `local` sees seven rows naming "gate.mode is local" without the word committed. The pages and the tests pin the exact string and explain it; changing it means editing all of them together. Not a defect.
- **F2 — non-blocking, `/codeo:implement`'s.** No test pins a committed value that is neither `github` nor `local` combined with a user `local` (the rulesets are read, as before). The behaviour is correct and unchanged; a regression guard only.
- Accepted implement minors, recapped and not raised: `gate_rows` is a global used only by `gate_all_skipped`; `doctor_gate_local_skips_the_ruleset_reads` still lists the seven rows itself; the pin's positive check is looser than its retired-phrase checks (it fails on every old page).

No pre-existing debt next to the diff is load-bearing. No issue was filed from this pass; F1 and F2 are routed to `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-19 — round 1: clear, forward to close · cost: codeo 1.4.0 · 11m · opus-5-5 327k in + 3.5M cached / 13k out · sonnet-5-5 267k in + 602k cached / 4k out · time: model 11m13s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 11m23s · on linux-x86_64
