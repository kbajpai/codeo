# Issue #220 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Updated | 2026-11-28 |

## Where this stands

Round 2, after a send-back from `/codeo:qc` round 1 (criterion 1 failed at run 19 of 20 on `tests/home-guard.test.sh`). Q7-Q10 are answered (the engineer's picks); the plan `docs/plans/2026-11-28-test-determinism-220.md` is committed and stays as written until they are answered. A second loop of 30 loaded full-suite runs, keeping the full output of any failure, passed 30 of 30, so the home-guard failure is not reproduced. `bash tests/run.sh` passes on this branch as it is (73 s, 18 CPUs, git 2.53.0).

What exploration found:

- **The SIGPIPE race is confirmed from the CI log.** Run 46089672906 attempt 2 failed on `tests/close-skill.test.sh:522` (`awk … docs/skills.md | grep -qF …`) and `tests/role-guard.test.sh:26` (`grep -A3 … | grep -q …`, skill `qc`). `grep -E '\|\s*grep\s+-[a-zA-Z]*q' tests/*.sh` gives 42 lines in 10 files: `devcontainer` 15, `cmd-mode` 13, `close-skill` 6, `codeo-command` 2, and one each in `example`, `init-skill`, `install`, `role-guard`, `sync-main`, `skills` (that one is a comment). No pipeline breaks the line before `grep -q`. The same race exists for the other early-exit consumers: 51 more lines pipe into `head` or `grep -m` (Q1).
- **A guard for this already exists, for one file.** `tests/readme.test.sh` has a `pipefail-safe` check on itself (it tells the author to write `grep -q … <(producer)`), and #193's plan turns it into a function `pipefail_hits <file>` with fixtures under `tests/fixtures/pipefail-safe/` (Q2).
- **The `live.test.sh` failure is not reproduced, and I have no single cause for it (Q3).** The CI log (attempt 1) shows only `round 9 published: want [1] got [0]`: both beats exited 0 and the ref did not change. In 4,300 instrumented rounds here (36 busy loops on 18 CPUs, then pinned to 4 CPUs) the ref changed every time. What the instrumenting did show is a race in the test's own `live` helper: the date counter (`$scratch_root/seq`) is read and written by both background beats, so in about 93% of rounds both get the same number and, within one second, write byte-identical commits; three times in 1,800 rounds one beat read the file while the other had truncated it and restarted the counter at 1. Neither alone makes a round's commit equal the previous round's, which is what the failed assertion needs; two restarts in a row would. The other candidate is both pushes being refused, which the test tolerates on stderr; reading git 2.56.1's `receive-pack` and ref-lock code (the CI's version; this container has no compiler to build it) I found no path where both lose.
- **`tests/sandbox.test.sh`:** `pin_setup` (lines 409 and 417) runs the real `git add .sbx` under the machine's global config. Only the two cases at lines 1099 and 1114 set `GIT_CONFIG_GLOBAL`. My call, unless you object: the file exports `GIT_CONFIG_GLOBAL` (an empty scratch file), `GIT_CONFIG_NOSYSTEM=1` and `XDG_CONFIG_HOME` (a scratch directory, so `~/.config/git/ignore` cannot apply either) once at the top, and a new case proves it with a global excludes file that lists `.sbx`.
- **Other calls I am making:** the rewrite form is the one `readme.test.sh` already prescribes (`grep -q … <(producer)`, or a here-string when the output is already in a variable); a `changelog.d/220.md` fragment; one paragraph in `CONTRIBUTING.md` on the rule. No script under test and no CI file changes.
- **Leases.** `tests/close-skill.test.sh` and `tests/init-skill.test.sh` fall under the `skill` resource, so the footprint lists `skill:close` and `skill:init`. Neither #227 nor #193 lists them.

## Questions

### Q1 — Does the fix stop at `| grep -q`, or cover every early-exit consumer (`head`, `grep -m`)?

**Why it matters:** criterion 2 names `grep -q` only. `producer | head -n 1` and `producer | grep -m1` under `pipefail` fail the same way for the same reason, and there are 51 such lines in the tests. Covering them roughly doubles the diff and widens the overlap with #227 and #193; leaving them means a rerun can still be needed for the same cause in a different spelling.

**Options:**
- **`grep -q` only** (41 code lines, 10 files); the `head`/`grep -m` lines are recorded for `/codeo:triage` as later work.
- **Every early-exit consumer** in `tests/*.sh`.
- **`grep -q` everywhere, plus `head`/`grep -m` only where the producer can print more than one line** (a producer that prints one short line cannot be killed).

*Recommendation:* the third. It removes the real exposure without rewriting lines like `sed -n 3p file | head -n 1` that cannot fail.

**Answer:**
The third: `grep -q` everywhere, plus `head`/`grep -m` only where the producer can print more than one line. (engineer, in the conversation: "go with your picks", 2026-11-28; recorded here by the skill)

### Q2 — Should a test keep the pattern from coming back across the whole suite?

**Why it matters:** criterion 2 is a statement about every test, and without a guard the next `| grep -q` reintroduces the flake unnoticed. #193 is building the guard function `pipefail_hits` inside `tests/readme.test.sh`, for that file alone, and has not been implemented yet.

**Options:**
- **No guard:** the plan proves criterion 2 once with a `grep` and `CONTRIBUTING.md` states the rule.
- **A new `tests/pipefail-safe.test.sh`** with its own small check over every `tests/*.sh` (a regex for `| grep -q` on one line or across a line break, comments skipped, a self-check on two inline samples). It duplicates part of #193's function; unifying the two is later work.
- **Sequence after #193** and extend its `pipefail_hits` to the whole suite.

*Recommendation:* the second. It does not wait on #193 and touches none of its files; the duplication is about ten lines.

**Answer:**
The second: a new `tests/pipefail-safe.test.sh` with its own small check over every `tests/*.sh`. (engineer, in the conversation: "go with your picks", 2026-11-28; recorded here by the skill)

### Q3 — The `live.test.sh` failure could not be reproduced here. How should criterion 4 ("a recorded cause and a fix or a stated bound") be met?

**Why it matters:** see *Where this stands*. I can remove the race I did find and make any remaining failure explain itself, but I cannot honestly record that as *the* cause of "round 9". Getting the actual cause needs the failure to happen again on the CI's git (2.56.1) with diagnostics on.

**Options:**
- **Fix what was found, and make the assertion self-diagnosing.** The test gives each simultaneous beat its own date before starting it (so two beats never write the same commit and a published commit can never equal the previous round's), and on a failed round prints both commit dates, both stderr files and the ref before and after. The plan records the cause as "the helper's shared counter; the CI failure itself not reproduced" and states the bound: at most one of two simultaneous beats may be refused, which `scripts/live.sh` documents.
- **Diagnose on CI first.** A throwaway draft pull request (as #215 was) carrying only the diagnostics, rerun until it fails, then the fix. It gives a real cause; it costs CI runs and an unknown wait, and needs your go-ahead to open the pull request.
- **Both:** the first option now, and the draft pull request only if `tests` fails on this test again.

*Recommendation:* the third. If the counter is the cause, the fix ends it; if it is not, the next failure prints what is needed and nothing is lost meanwhile.

**Answer:**
The third: fix the counter race and make the assertion self-diagnosing now; a throwaway draft pull request for diagnostics only if `tests` fails on this test again. (engineer, in the conversation: "go with your picks", 2026-11-28; recorded here by the skill)

### Q4 — What counts as "20 times in a row under parallel load", and where is it run?

**Why it matters:** it is the plan's final proof. One run takes about 73 s here on 18 CPUs; the CI runner has 4. The second half of the criterion ("the `tests` check no longer needs a rerun") can only be observed after the merge.

**Options:**
- **In this container, pinned to 4 CPUs with twice the workers:** 20 runs of `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh`, each ending `all cases passed`, as one loop written in the plan (about an hour).
- **The same, plus background CPU load** (8 busy loops on the same 4 CPUs), closer to the worst CI case and slower still.
- **On CI:** 20 reruns of `tests` on this issue's pull request.

*Recommendation:* the first, as an ad-hoc loop and no new script in the repository; `/codeo:qc` repeats it.

**Answer:**
The first: 20 runs in this container pinned to 4 CPUs with `CODEO_TEST_JOBS=8`, as an ad-hoc loop and no new script in the repository. (engineer, in the conversation: "go with your picks", 2026-11-28; recorded here by the skill)

### Q5 — Overlap with #227: `tests/cmd-mode.test.sh` and `tests/devcontainer.test.sh`

**Why it matters:** #227 (branch `chore/227-close-223-qc-leftovers-untrue`, assignee kbajpai, step `plan (working)`, waiting on its `implement.md` Q1) lists `tests/cmd-mode.test.sh` and `tests/devcontainer.test.sh` in its footprint. This plan rewrites 13 and 15 `| grep -q` lines in them. #227's plan adds assertions to `tests/devcontainer.test.sh` (its Task 8) and only runs `tests/cmd-mode.test.sh`; the edits are to different lines, so a textual conflict is unlikely but whichever merges second rebases.

**Overlap tokens (as `overlap.sh` prints them):** #227 `glob:tests/cmd-mode.test.sh`, #227 `glob:tests/devcontainer.test.sh`.

**Options:** proceed and coordinate · sequence after #227 · re-scope (leave these two files to a later issue).

*Recommendation:* proceed and coordinate. With the guard of Q2, any `| grep -q` #227 adds is caught at the merge.

**Answer:**
Proceed and coordinate. (engineer, in the conversation: "go with your picks", 2026-11-28; recorded here by the skill)

### Q6 — Overlap with #193: `tests/install.test.sh`

**Why it matters:** #193 (branch `docs/193-close-179-182-qc-leftovers`, assignee kbajpai, step `plan (working)`, waiting on `/codeo:implement`) lists `tests/install.test.sh` in its footprint and edits lines 518-524. This plan changes one pipeline at line 1686. #193 also owns `tests/readme.test.sh` and `tests/fixtures/pipefail-safe/**`, which this plan does not touch under Q2's recommendation.

**Overlap token (as `overlap.sh` prints it):** #193 `glob:tests/install.test.sh`.

**Options:** proceed and coordinate · sequence after #193 · re-scope (leave line 1686 to #193 or a later issue).

*Recommendation:* proceed and coordinate: the two edits are 1,100 lines apart.

**Answer:**
Proceed and coordinate. (engineer, in the conversation: "go with your picks", 2026-11-28; recorded here by the skill)

### Q7 — `tests/home-guard.test.sh` failed once in a 20-run load check and has not failed since. What should the plan do about a failure that cannot be reproduced?

**Why it matters:** QC round 1 (`qc.md`, F6, Q2 "fix it here") found run 19 of 20 failing on `tests/home-guard.test.sh`. The failing assertion was not captured. I then ran the same loop again, keeping the full output of any failing run: 30 runs, 0 failures; 268 single-file runs under CPU load earlier, 0 failures. So the cause is unconfirmed. The only wall-clock check in that file is `timed` (`tests/home-guard.test.sh:316-322`, used at lines 321, 322 and 331): a 30 KB command must be judged in 3 s, measured with `date +%s` (whole-second resolution, so a 2.01 s run can read as 3 and a 2.99 s run as 3 or 4). The whole file takes 3.3-3.5 s unloaded, and one judgement took up to 2 s with six busy loops on one CPU. The assertion exists to catch a quadratic blow-up in `hooks/home-guard.sh` (its comment at line 125: byte-wise so indexing a long command is cheap); a blow-up would take minutes, so the margin between "fine" and "broken" is two orders of magnitude and 3 s sits on the wrong side of load.

**Options:**
- **Widen the bound and make the failure explain itself.** The bound goes from 3 s to 15 s (still far below a quadratic blow-up), and a failing `timed` prints the elapsed seconds and the command's length; the plan records the cause as "most probable, not reproduced", as it does for the `live.test.sh` race.
- **Diagnose first.** Keep 3 s, add only the diagnostics, run the 20-run check on CI-like load until it fails again, then decide. Costs another round trip and an unknown wait.
- **Replace the wall-clock check with a structural one.** Assert the cost without a clock, for example that the hook's work on the 30 KB command is bounded by counting its subprocesses (none per byte), or compare the 30 KB time with the 10 KB time (a ratio, not seconds). More precise; more design, and it changes what the test pins.

*Recommendation:* the first. It follows the method this issue already uses for `live.test.sh` and keeps the test's purpose (catching a blow-up) intact.

**Answer:**
Widen the bound and make the failure explain itself: 3 s to 15 s, a failing `timed` prints the elapsed seconds and the command's length, and the cause is recorded as most probable, not reproduced. (engineer, in the conversation: "Go with your picks", 2026-11-29; recorded here by the skill)

### Q8 — Other tests assert elapsed time with a thin margin. Audit them here, or leave them?

**Why it matters:** `home-guard.test.sh` is probably not the only one. These bound elapsed time against a small number: `tests/live.test.sh:351-363` ("within timeout + 1s": `CODEO_LIVE_PUSH_TIMEOUT=2`, passes when elapsed ≤ 3, two cases), `tests/devcontainer.test.sh:1356-1395` (three cases: run took under 6 s, under 5 s and under 5 s, with `DS_GITCONFIG_WAIT=2`), and `tests/live-signal.test.sh:529-534` (returns within 12 s of a 30 s stub, a wide margin). Under the same load they can fail the same way, and fixing one and leaving the rest means the next red run is one of them. Widening all of them costs one edit each; each needs a margin that still catches what it pins (a push that ignores its timeout, a wait that never ends).

**Options:**
- **Audit and fix those with a thin margin.** The plan lists every bounded-time assertion in `tests/*.sh` with its bound and the unloaded and loaded time measured here, widens those where the loaded time exceeds half the bound (expected: `live.test.sh` 353 and 363, the `devcontainer.test.sh` cases at 6 s and 5 s), and records the rest as left alone with the reason.
- **Fix `home-guard.test.sh` only** and file the others (`/codeo:issue`, or a note for `/codeo:triage`).
- **Audit and record only:** the table goes in the plan and the outcome, no further edits.

*Recommendation:* the first. The issue is "deterministic under CI load", the audit is a read plus a handful of one-line bounds, and the loop that decides acceptance runs all of them. Overlap: `tests/devcontainer.test.sh` was also changed by #227 (merged); no workflow in flight lists the other files.

**Answer:**
Audit and fix those with a thin margin; list the rest as left alone with the reason. (engineer, in the conversation: "Go with your picks", 2026-11-29; recorded here by the skill)

### Q9 — Should the suite-wide guard reuse `tests/fixtures/pipefail-safe/hits.awk`, which `main` now has?

**Why it matters:** QC finding F1 (non-blocking, the plan's): `tests/pipefail-safe.test.sh` re-implements, more weakly, what `hits.awk` (merged by #193 after this plan chose a standalone guard) already does. `hits.awk` blanks quoted strings and comments, so a message or a `grep -qF 'x | grep -q' file` assertion does not trip it; the new guard flags both. `hits.awk` also reports `head` and `grep -m` consumers, 44 lines in the suite today, almost all harmless (Q1 chose to leave those alone), so reuse needs a way to ask it for the quiet-grep statements only. Two definitions of the same rule will drift. `tests/readme.test.sh` runs `hits.awk` on itself only, so the suite-wide scan is still this branch's job.

**Options:**
- **Reuse and extend `hits.awk`.** Add an awk variable (`-v only=quiet`) that restricts it to `grep -q`/`--quiet`/`--silent`; `tests/pipefail-safe.test.sh` calls it for every `tests/*.test.sh`, drops its own awk, keeps its self-check (now on `flagged.sh`/`clean.sh` plus one case for the new variable). `tests/readme.test.sh` is unchanged. Touches a fixture another test reads, so `tests/readme.test.sh` must stay green.
- **Keep the standalone guard** and record the duplication as a follow-up (a `## Notes` line for `/codeo:triage`).
- **Make `hits.awk` the guard for the whole suite**, including `head` and `grep -m`: fixes the other early-exit consumers too, but needs the 44 lines converted or waived, which Q1 declined.

*Recommendation:* the first: one definition, no false positives on quoted text, and the change is a few lines. The guard's regex and its known-misses comment go away.

**Answer:**
Reuse and extend `hits.awk` (an awk variable restricting it to quiet-grep statements); the guard drops its own awk. (engineer, in the conversation: "Go with your picks", 2026-11-29; recorded here by the skill)

### Q10 — Which of the other non-blocking QC findings (F2-F5) go into this round?

**Why it matters:** a plan round costs the same whether it carries two small edits or none, but each edit the plan adds is another thing `/codeo:qc` must grade again. The findings: **F2** `CONTRIBUTING.md:25` and `changelog.d/220.md` say the guard fails "any test that ends a pipeline in `grep -q`" while it has listed misses (resolved by Q9's first option, which removes most of them; the wording still needs an edit); **F3** the sandbox case's negative control (`tests/sandbox.test.sh:1475-1479`) accepts any non-zero exit of `pin_setup hostile-raw a b` instead of the ignored-path refusal; **F4** the `tests/devcontainer.test.sh:1993` rewrite sits in a stub with no `pipefail`, so it was only needed for the guard, and is harmless; **F5** `live.test.sh`, `sync-main.test.sh` and `devcontainer.test.sh` run real `git` on scratch repositories without the isolation `sandbox.test.sh` has.

**Options:**
- **Fold in F2 and F3, record F4 and F5.** F2's wording follows Q9's answer; F3 saves the control's stderr and checks it names the ignored path; F4 is left (rewriting it back would make the guard fail); F5 goes to `/codeo:triage` as a `## Notes` line with no issue number, as it is a larger change than this issue.
- **Fold in F2 only.**
- **Fold in none**; all four go to `/codeo:triage`.

*Recommendation:* the first.

**Answer:**
Fold in F2 and F3; record F4 and F5 (F5 as a `## Notes` line for `/codeo:triage`). (engineer, in the conversation: "Go with your picks", 2026-11-29; recorded here by the skill)

## Notes

- 2026-11-29 — later work: give `tests/live.test.sh`, `tests/sync-main.test.sh` and `tests/devcontainer.test.sh` the git-config isolation `tests/sandbox.test.sh` has (qc.md round 1, F5); for `/codeo:triage`.



## Outcome

**Plan:** `docs/plans/2026-11-28-test-determinism-220.md` (unstaged until the engineer commits it). Shape: an executable plan under `docs/plans/`, nine tasks; no reference doc, since nothing outlives the plan except the rule, which `CONTRIBUTING.md` carries.

**Decisions** (Q1-Q6, answered "go with your picks", 2026-11-28):
- Q1 — `grep -q` everywhere (41 lines, 9 files), `head`/`grep -m` only where the producer can write more than one 4 KB chunk and the status is tested; Task 5 audits them and expects none.
- Q2 — a new `tests/pipefail-safe.test.sh` for the whole suite, with an allowlist that makes the per-file tasks independent; it duplicates part of #193's function on purpose.
- Q3 — fix the `live.test.sh` helper's shared date counter and make the assertion print its diagnostics; a diagnostic draft pull request only if `tests` fails on it again. The cause is recorded as most probable, not reproduced.
- Q4 — acceptance: 20 runs pinned to 4 CPUs with 8 workers, in this container, as an ad-hoc loop.
- Q5, Q6 — proceed and coordinate with #227 and #193.
- `tests/sandbox.test.sh` isolates itself from the global, system and XDG git config (the plan's call).

**Rejected:** a guard that waits for #193; fixing `head`/`grep -m` wholesale; diagnosing on CI first.

**Documentation:** `CONTRIBUTING.md` (`## Tests`) and `changelog.d/220.md`. No wiki module.

**Intake questions resolved:** none; init left none open.


### Round 2

2026-11-29
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-11-28-test-determinism-220.md`, its new `## Round 2` section (tasks 10-14; tasks 1-9 stay as built), unstaged until the engineer commits it.

**Why:** QC's 20-run load check failed at run 19 on `tests/home-guard.test.sh` (F6). The failing assertion was not captured and 30 further loaded full-suite runs and 268 single-file runs did not reproduce it; the cause is recorded as most probable, not reproduced (the file's whole-second 3 s check on a command that took up to 2 s under load).

**Decisions** (Q7-Q10, "go with your picks"): widen `home-guard`'s bound to 15 s and print what it measured; audit every bounded-time assertion and widen the thin ones (`live.test.sh`, `devcontainer.test.sh`, the polls in `live-signal.test.sh`); the suite-wide guard reuses `hits.awk` through an `only=quiet` variable; fold in F2 (the "any test" wording) and F3 (the sandbox control's stderr check); F4 left, F5 recorded under `## Notes` for `/codeo:triage`.

**Rejected:** keeping 3 s and diagnosing on CI first; replacing the wall-clock check with a structural one; keeping the standalone guard; making `hits.awk` the guard for `head` and `grep -m` too.

**Documentation pages:** `CONTRIBUTING.md` `## Tests` and `changelog.d/220.md`. No wiki module.

**Intake questions resolved:** none.

### Footprint

```
files:      tests/pipefail-safe.test.sh, tests/fixtures/pipefail-safe/hits.awk, tests/cmd-mode.test.sh, tests/devcontainer.test.sh, tests/close-skill.test.sh, tests/role-guard.test.sh, tests/init-skill.test.sh, tests/codeo-command.test.sh, tests/example.test.sh, tests/install.test.sh, tests/sync-main.test.sh, tests/live.test.sh, tests/live-signal.test.sh, tests/home-guard.test.sh, tests/sandbox.test.sh, CONTRIBUTING.md, changelog.d/220.md, docs/plans/2026-11-28-test-determinism-220.md
wiki:       none
exclusive:  skill:close, skill:init
sequenced:  beside #227 — tests/cmd-mode.test.sh, tests/devcontainer.test.sh (Q5); beside #193 — tests/install.test.sh (Q6)
```

## Log

- 2026-11-28 — Q1-Q6 raised · cost: 13m · fable-5-2 104k in + 1.8M cached / 27k out
- 2026-11-28 — planned: docs/plans/2026-11-28-test-determinism-220.md · cost: 47m · sonnet-5-5 146k in + 1.8M cached / 33k out
- 2026-11-29 — round 2: Q7-Q10 raised (send-back from qc.md round 1) · cost: 37m · fable-5-2 355k in + 774k cached / 3k out · sonnet-5-5 28k in + 2.9M cached / 4k out
- 2026-11-29 — planned round 2: docs/plans/2026-11-28-test-determinism-220.md (Round 2 section) · cost: 51m · fable-5-2 355k in + 774k cached / 3k out · sonnet-5-5 58k in + 7.4M cached / 28k out
