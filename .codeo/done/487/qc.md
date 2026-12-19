# Issue #487 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/487 |
| Branch | `docs/487-close-documentation-leftovers-483-release` |
| Updated | 2026-12-18 |

## Where this stands

Round 2 (asked for with `agy & claude`) is written: clear, forward to `/codeo:close`. No blocking finding from Claude or agy; non-blocking wording notes F1-F9 are recorded for `/codeo:triage`. Nothing is open as a question.

## Questions

None.

## Notes

- 2026-12-18 — **Non-blocking findings recorded for `/codeo:triage`**, none filed (`/codeo:issue` is refused in this container): F1-F9 across the two rounds, all wording in pages or the plan this change wrote. No issue number was filed for this pass.

## Outcome

### Round 1 — 2026-12-18

sync-main: the branch already contains origin/main
Graded base: 814a0f61968202ec63f21c419274f4918c8b7b13

**Scope.** `overlap.sh 487` printed nothing (exit 0); `overlap.sh --outside 487` printed nothing (exit 0). `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/487/*.md`, `CONTRIBUTING.md`, `changelog.d/487.md`); no `deploy=` line (no environment configured). `git diff origin/main...HEAD --stat`: 18 files, +463/−17 (the dossier and plan files included). `qc/invariants-extra` and `qc/wiki-rules` overlay sections: none (exit 3); no invariants file; no `wiki` module.

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`: `1 case(s) failed`, `failed: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `suite exit=1`. This is the known sandbox failure (`rm` in this container is a harness wrapper, exit 127), the same case `/codeo:qc` recorded for #483; no other case failed. It was not re-run on `origin/main` in this pass. `git diff 814a0f6 HEAD -- scripts lib | grep '^[+-][^+-]' | grep -vc '^[+-]#'` prints `0`: only comment lines changed in code files; `install.sh` and `.devcontainer/` scripts are untouched.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `docs/release-checklist.md` step 5: `doctor` skips ruleset checks under `gate.mode: local`; `tools/rulesets.sh check` is the only ruleset check and does not run `ruleset-claims`; consistent with F7 on macOS | the page's step 5 (greps for `not checked, gate.mode is local`, `only ruleset check`, `setsid`, `ruleset-claims` print 1, 1, 1, 2); `scripts/doctor.sh:662-664` (the `ruleset` row and the six `ruleset-*` rows, seven, print `ok … not checked, gate.mode is local`); the page tells the reader to run `doctor` on the Linux gatekeeper or in a dev container because a macOS host checkout fails its `gate` row | met |
| 2 | `CONTRIBUTING.md`: macOS host fails the `gate` row; every command whose absence fails it; `ssh` probe only when `macMode` is not `off` | the paragraph "The local merge queue here" read in full; `scripts/doctor.sh:902-935` (loop `flock setsid git gh jq shellcheck`, `tar` when `macMode` is not `off`, `setsid --wait`, shellcheck pin, `ssh` branch: `fail` under `required`, `unverified` otherwise) | met |
| 3 | `docs/gate.md`: `--no-merge` with proof comment and `gate.macHost` have run; "not run" lists only a merge through the gate and `codeo gate watch` | `docs/gate.md` "First run" read in full: "Two things have not been run: a pull request that merges through the gate, and `codeo gate watch`"; the runs themselves are recorded in the proof comment on #483 (point 8) and cannot be re-run here | met |
| 4 | Both `install.sh` messages (`:774`, `:785`) documented; overlay home-sync pointer in `docs/setting-up.md` and `.devcontainer/README.md`; the `usage.sh:72` stderr line documented | `docs/installing.md` shows `install: <path> was not codeo's own command; replaced by codeo's own` (`install.sh:785`) and `install failed part-way: …` (`:774`); `grep -c 'home-sync sentence'` prints 1 for both pages; `grep -c 'the agy runs could not be read' docs/clock.md` prints 1, matching `scripts/usage.sh:72` | met |
| 5 | `scripts/clock.sh`, `docs/clock.md` and the sibling comments agree with `lib/epoch.jq:7` on `Z`, `±HH:MM`, `±HHMM` | `HHMM` appears once in each of `scripts/clock.sh`, `docs/clock.md`, `lib/epoch.jq`, `lib/clock.jq`, `scripts/usage.sh`, `docs/handoff.md`; `grep -rn 'ISO-8601 UTC' scripts lib docs/*.md skills` prints nothing; `lib/epoch.jq:7` regex `(Z\|[+-][0-9]{2}:?[0-9]{2})` | met |
| 6 | Every added sentence checked against its script; `tests/run.sh` shows no new failure | the independent review below checked each added claim against the code; the suite result above is the known sandbox case only | met |

**Documentation check.** The change is documentation. Every page the plan named is changed (`docs/release-checklist.md`, `CONTRIBUTING.md`, `docs/gate.md`, `docs/installing.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `docs/clock.md`, `docs/handoff.md`), and the changelog fragment `changelog.d/487.md` is written. The review found no page still saying the old thing (no "Four/Three things have not been run", no "ISO-8601 UTC" for `--since`, no `doctor` ruleset claim under `local` that contradicts the new text; `docs/troubleshooting.md` already says the seven rows read `not checked`). No diagram changed.

#### Review

Independent reviewer on `opus`, given the criteria, no dossier. No Critical or Important findings. It confirmed the added claims against `scripts/doctor.sh`, `install.sh`, `scripts/usage.sh`, `lib/epoch.jq` and `docs/home-checkout.md`. Its five Minor findings, classified here:

- **F1 — non-blocking, `/codeo:plan`'s.** `docs/installing.md:182` says the files are moved "the helper files first and `codeo` last"; `install.sh:738-744` moves every file except `codeo` first (the man page and completions too). The code does what the plan's Task 4 said; the plan's wording was narrower than the code.
- **F2 — non-blocking, `/codeo:plan`'s.** `docs/installing.md:163` says the installer "prints these two lines"; when the old command was a symbolic link, `install.sh:781-782` prints a third line (`… was a symbolic link to …; replaced by a regular file`) first. An edge case; the page already says elsewhere that a symbolic link is replaced by a regular file.
- **F3 — non-blocking, `/codeo:plan`'s.** `CONTRIBUTING.md:77` says `unverified` is "printed as `ok`"; that is true of the plain output only, `--markdown` shows `unverified` (`scripts/doctor.sh:1261`). The plan's Task 2 used the same wording.
- **F4 — non-blocking, `/codeo:plan`'s.** The new sentence in `docs/setting-up.md` step 5 has the reader edit the `triage`, `cleanup` and `issue` overlays by hand but does not say to commit and push them to the base branch, which step 6's pull of "the files pushed in steps 1, 2 and 5" depends on (the step's own earlier text says it only for `init.md`). The plan's Task 5 text did not ask for it.
- **F5 — non-blocking, `/codeo:implement`'s.** In `docs/release-checklist.md` step 5 the `board` row sentence now sits inside the "With `gate.mode` `github`" paragraph, which can read as github-only, while the `local` paragraph says `doctor` still runs for `board`.

A recap of the parked per-task minors (long lines in step 5 and in the `ssh` sentence, the `scripts/clock.sh:11` comment line) is in `implement.md` Notes. None is blocking, and none on its own sends the change back.

Declined to judge by the reviewer: the real-hardware runs themselves (history, not code), "stock macOS has neither `flock` nor `setsid`" (a platform fact from #483's F7), and the plan's own issue numbers (plans carry them by convention).

**Routing.** No blocking finding; every acceptance criterion is met; the suite shows only the known sandbox failure.

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-19

sync-main: the branch already contains origin/main
Graded base: 814a0f61968202ec63f21c419274f4918c8b7b13

Asked for again with `agy & claude`: the same tree as round 1 plus the round-1 dossier commit (`git diff origin/main...HEAD --stat`: 19 files, +530/−17, the dossier and plan files included); no code or page changed since round 1.

**Scope.** `overlap.sh 487` and `overlap.sh --outside 487` printed nothing (exit 0). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line (no environment configured). No invariants file, no overlay rules, no `wiki` module.

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`: `1 case(s) failed`, `failed: review.test.sh`, `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `suite exit=1`: the known sandbox failure (`rm` in this container is a harness wrapper), the only failing case.

**Acceptance criteria.** Unchanged since round 1, and judged again on this pass's evidence: the page text read at the lines round 1 names, `scripts/doctor.sh:662-664` and `:902-935`, `install.sh:774` and `:785`, `scripts/usage.sh:72`, `lib/epoch.jq:7`; both reviewers re-checked each against the code.

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Release-checklist step 5: `doctor` skips ruleset checks under `local`; `rulesets.sh check` is the only ruleset check, without `ruleset-claims`; consistent with F7 | step 5 text; `scripts/doctor.sh:662-664` (seven rows `not checked`); `tools/rulesets.sh` has no claims check | met (see F7 for one overstatement) |
| 2 | `CONTRIBUTING.md`: macOS host fails the `gate` row; every command; `ssh` probe only when `macMode` is not `off` | the paragraph; `scripts/doctor.sh:902-935` | met |
| 3 | `docs/gate.md`: `--no-merge` and `gate.macHost` have run; "not run" lists only a merge through the gate and `codeo gate watch` | `docs/gate.md` "First run"; the runs themselves are recorded in the proof comment on #483 and cannot be re-run here | met |
| 4 | Both installer messages; overlay home-sync pointer in both pages; the `usage.sh:72` line | `docs/installing.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `docs/clock.md` read against `install.sh:774,785`, `docs/home-checkout.md:74`, `scripts/usage.sh:72` | met |
| 5 | Offset forms agree with `lib/epoch.jq:7` | `HHMM` in all six files; no `ISO-8601 UTC` left in `scripts`, `lib`, `docs/*.md`, `skills` | met |
| 6 | Every added sentence checked; no new test failure | both reviews below; the suite result above | met |

**Documentation check.** As in round 1: every page the plan named is changed, the changelog fragment exists, no diagram changed, and no page still says the old thing.

#### Review — Claude

Reviewer on `opus`, given the criteria and no dossier. No Critical or Important findings. Its six Minor findings, classified here (three repeat round 1's F1, F2 and F5 and are not re-numbered):
- Repeats: the `board` row sentence sitting inside the github-mode paragraph (F5), "the helper files first and `codeo` last" (F1), "these two lines" (F2). `source: claude`, non-blocking, unchanged.
- **F6 — non-blocking, `/codeo:plan`'s.** `docs/clock.md:136` says `usage.sh` "prints the line without the agy groups" when the agy records cannot be read; under `--agy-only` there are no Claude groups and `scripts/usage.sh:100` prints `nothing recorded since <since>`. The plan's Task 6 wording did not distinguish the mode. `source: claude`.
- **F7 — non-blocking, `/codeo:plan`'s.** `docs/release-checklist.md:80` says `bash tools/rulesets.sh check` is "then the only ruleset check"; step 5's own command block also runs `gh ruleset list`, and the page requires all four rulesets `active`. "The only check that compares the rulesets with `.github/rulesets/`" would be exact. The issue's own criterion uses the shorter phrase, and the sentence continues "it compares the live rulesets with `.github/rulesets/`", so the meaning is clear. `source: claude`.
- **F8 — non-blocking, `/codeo:plan`'s.** `docs/setting-up.md` step 5 and `.devcontainer/README.md` step 8 say to add the home-sync sentence to the other overlays "by hand"; the delete-and-run-`containers.sh` route given for `init.md` works for them too, so "by hand" is incomplete rather than wrong. `source: claude`.

Declined to judge by the reviewer: the real-hardware runs (history), "stock macOS has neither `flock` nor `setsid`" (a platform fact from F7 of #483), the plan's own issue numbers, and whether `Config schema: 1 (unchanged)` is accepted in a fragment (it is: round 1's proof, and `bash tests/changelog.test.sh` ends `all cases passed`).

#### Review — agy

`agy` ran (`review.sh run qc`, exit 0; sent `criteria.md`, `diff.patch` and `description.txt`, 55722 bytes, no repository tree). Its summary: all acceptance criteria met. One finding:
- **F9 — non-blocking, `/codeo:plan`'s.** The committed plan `docs/plans/2026-12-18-close-documentation-leftovers-487.md:31` writes the engineer's Mac host name inline in a constraint that says it appears in no page. The name is already committed in `.codeo/config.json` (`gate.macHost`), no page carries it, and the plan is a working document; recorded, not blocking. `source: agy`.

**Routing.** No blocking finding from either reviewer; every acceptance criterion is met; the suite shows only the known sandbox failure. F1, F2, F5-F9 are non-blocking wording notes for `/codeo:triage`; none was filed (`/codeo:issue` is refused in this container).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-18 — qc round 1: clear, forward to /codeo:close · cost: codeo 1.4.0 · 10m · opus-5-5 362k in + 2.3M cached / 11k out · sonnet-5-5 37k in + 1.5M cached / 6k out · time: model 9m54s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m02s · on linux-x86_64
- 2026-12-19 — qc round 2 (agy & claude): clear, forward to /codeo:close · cost: codeo 1.4.0 · 10m · opus-5-5 121k in + 2M cached / 12k out · sonnet-5-5 33k in + 2.4M cached / 5k out · agy 29k in + 38k cached / 17k out (16k thinking, 1m42s, 1 run) · time: model 10m01s · tools 0m03s · network 0m05s · engineer 0m00s · idle 0m00s · wall 10m09s · on linux-x86_64
