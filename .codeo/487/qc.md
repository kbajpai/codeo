# Issue #487 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/487 |
| Branch | `docs/487-close-documentation-leftovers-483-release` |
| Updated | 2026-12-18 |

## Where this stands

Round 1 is written: clear, forward to `/codeo:close`. No blocking finding; five non-blocking ones (F1-F5), recorded for `/codeo:triage`. Nothing is open as a question.

## Questions

None.

## Notes

- 2026-12-18 — **Non-blocking findings recorded for `/codeo:triage`**, none filed (`/codeo:issue` is refused in this container): F1-F5 below, all wording in pages this change wrote. No issue number was filed for this pass.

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

## Log

- 2026-12-18 — qc round 1: clear, forward to /codeo:close · cost: codeo 1.4.0 · 10m · opus-5-5 362k in + 2.3M cached / 11k out · sonnet-5-5 37k in + 1.5M cached / 6k out · time: model 9m54s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m02s · on linux-x86_64
