# Issue #220 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Updated | 2026-11-28 |

## Where this stands

Planned and approved: `docs/plans/2026-11-28-test-determinism-220.md` (unstaged). Q1-Q6 are answered. `bash tests/run.sh` passes on this branch as it is (73 s, 18 CPUs, git 2.53.0).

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

## Notes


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

### Footprint

```
files:      tests/pipefail-safe.test.sh, tests/cmd-mode.test.sh, tests/devcontainer.test.sh, tests/close-skill.test.sh, tests/role-guard.test.sh, tests/init-skill.test.sh, tests/codeo-command.test.sh, tests/example.test.sh, tests/install.test.sh, tests/sync-main.test.sh, tests/live.test.sh, tests/sandbox.test.sh, CONTRIBUTING.md, changelog.d/220.md, docs/plans/2026-11-28-test-determinism-220.md
wiki:       none
exclusive:  skill:close, skill:init
sequenced:  beside #227 — tests/cmd-mode.test.sh, tests/devcontainer.test.sh (Q5); beside #193 — tests/install.test.sh (Q6)
```

## Log

- 2026-11-28 — Q1-Q6 raised · cost: 13m · fable-5-2 104k in + 1.8M cached / 27k out
- 2026-11-28 — planned: docs/plans/2026-11-28-test-determinism-220.md · cost: 47m · sonnet-5-5 146k in + 1.8M cached / 33k out
