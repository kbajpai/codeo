# Issue #220 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/220 |
| Branch | `fix/220-make-shell-tests-deterministic-under` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 is written: back to `/codeo:plan` (Q1 and Q2 answered). Nothing is open.

## Questions

### Q1 — Overlap with #198: `tests/close-skill.test.sh` and `exclusive:skill:close`

**Why it matters:** `overlap.sh 220` printed three pairs not yet raised in this issue's dossiers: #198 `exclusive:skill:close`, #198 `glob:tests/close-skill.test.sh`, #198 `tests/close-skill.test.sh`. #198 (branch `feat/198-stop-run-files-intake-drafts`, assignee kbajpai, step `init (working)`, waits on `/codeo:plan`) plans to change `skills/close/SKILL.md` and `tests/close-skill.test.sh`. This branch changed six lines of `tests/close-skill.test.sh` (the `| grep -q` rewrites, among them the CI failure at line 522) and holds the `skill:close` lease since 2026-11-28T23:37:51Z. #198's footprint already reads `sequenced:  locked — skill:close behind #220 (Q6); after #220 — both change tests/close-skill.test.sh (Q7)`, and its branch has changed nothing yet (`changed: none`).

**Options:** proceed and coordinate · sequence after #198 · re-scope (drop this branch's `tests/close-skill.test.sh` changes) · for `exclusive:`, the lock, which this issue already holds.

*Recommendation:* the lock: `locked — skill:close behind #220` from this side too. This issue holds the lease, #198 has already chosen to wait for it, and `/codeo:close` releases it at the merge. Re-scoping would put back the race this issue exists to remove.

**Answer:**
The lock: `locked — skill:close behind #220` (engineer, in the conversation: "Go with your pick", 2026-11-29; recorded here by the skill).

### Q2 — Criterion 1 failed at run 19 of this pass's own 20-run check, on `tests/home-guard.test.sh`, a file this branch did not touch. Fix it here, or file it and count criterion 1 as met for the three causes?

**Why it matters:** criterion 1 reads "`bash tests/run.sh` passes 20 times in a row under parallel load, and the `tests` check no longer needs a rerun for these causes." This pass ran `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh` 20 times on `595e4cd`: runs 1-18 ended `all cases passed`, run 19 ended `failed: home-guard.test.sh` and the loop stopped. The loop keeps only each run's last line, so the failing assertion was not captured, and I could not reproduce it (268 later single-file runs under load all passed). The only wall-clock assertion in that file is `tests/home-guard.test.sh:318-322`, "a 30 KB command is judged in 3 s" (`timed`, used at lines 321, 322 and 331): the whole file takes 3.3-3.5 s unloaded, and on one CPU with six busy loops a single judgement took up to 2 s of the 3 s bound. That fits a load flake of exactly the kind this issue names, but it is not proven to be the one that failed. The earlier 20 green runs in `implement.md` ran on `62089d7` and `c1ad9a1`; this pass is the one that counts for the verdict (and this issue's own CI cost, six red runs, came from flakes of this kind).

**Options:**
- **Fix it here.** Back to `/codeo:plan`: the plan adds `tests/home-guard.test.sh` to its footprint (the plan's footprint does not list it, so `overlap.sh --outside` would fail the pull request otherwise), captures the actual failure under load first, and fixes it; `/codeo:implement` and a new QC round follow. Criterion 1 stays as written.
- **File it and clear this change.** `/codeo:issue` files the `home-guard.test.sh` flake as its own issue; this round's verdict reads criterion 1 as met for the causes the issue names (the three fixed here), recording that run 19 failed on a fourth cause and why it was judged out of scope. The `tests` check may still need a rerun until that issue is fixed.
- **Widen the check only.** Re-run the 20 runs, capturing each failing run's full output, before deciding either way.

*Recommendation:* fix it here (the first). Criterion 1 is an explicit acceptance criterion and says "20 times in a row" without limiting it to causes; leaving the loop at 18 means the next red `tests` run is the one this issue was filed to end. The plan already knows the method (capture the cause, fix or bound it, state it), and it is one file and one assertion.

**Answer:**
Fix it here — back to `/codeo:plan` (engineer, in the conversation: "Go with your picks", 2026-11-29; recorded here by the skill).

## Notes

**Round 1 evidence** (graded tree `595e4cd`; `Graded base: cd4a786cf4cfeadc2cf15b956ca7bcbdbd1fbc4a`, the sync merged `origin/main` (2 commits, `sync-main: also changed on main: tests/devcontainer.test.sh`, `… tests/install.test.sh`) and later passes found the branch already contained it; `Behind: merged 2 commit(s) from origin/main before grading`):
- `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified paths `.codeo/220/*`, `CONTRIBUTING.md`, `changelog.d/220.md`); no `deploy=` line, no environment configured.
- Build: `bash -c true` (the `shell` suite's `build`) exit 0.
- Suite: `bash tests/run.sh` → `all cases passed` (1m10s). The files the sync changed on `main` (`devcontainer`, `install`) and every file this branch changed pass inside it.
- Criterion 2: `bash tests/pipefail-safe.test.sh` → `all cases passed`; a hand scan of `tests/*.sh` for a pipe into `grep` with a quiet flag, comments excluded, counted 0.
- Criterion 3: `GIT_CONFIG_GLOBAL=<file with core.excludesFile → ignore listing .sbx> XDG_CONFIG_HOME=<dir> bash tests/sandbox.test.sh` → `all cases passed`.
- Criterion 4: cause, fix and bound are in `implement.md`'s Outcome and in the comment above the case in `tests/live.test.sh`; `bash tests/live.test.sh` passes inside the suite run.
- Documentation: `CONTRIBUTING.md` `## Tests` and `changelog.d/220.md` read against the code by the reviewer and by me; the plan's "one page moves" holds. `overlay.sh qc wiki-rules` and `invariants-extra` exit 3 (none); no invariants file; `overlap.sh --outside 220` printed nothing; `scripts/`, `lib/`, `hooks/`, `skills/`, `templates/`, `.github/` are unchanged (empty `git diff --stat`).
- Independent review (`QC review:`, opus, range `cd4a786..595e4cd`, given only the criteria and the issue): no Critical, no Important; "Ready to merge: With fixes" on documentation wording and a duplicate guard. It confirmed no `grep -q` pipeline is left (four ways), that the rewrites keep their meaning, that `next_n` removes the concurrent counter access and that the sandbox isolation precedes every case. It also found that the rewrite of `tests/codeo-command.test.sh:2689` removes a false pass (a SIGPIPE'd first `grep` made the negated pipeline true).

**Findings so far** (both answers; none is raised again in the round unless Q2's answer changes it):
- F1 — non-blocking; plan's: `tests/pipefail-safe.test.sh` re-implements, more weakly, the check `tests/fixtures/pipefail-safe/hits.awk` already provides (#193, merged as `15eca8b` after Q2 of the plan chose a standalone guard): it flags a quoted `| grep -q` inside a string or a comment, which `hits.awk` blanks, and `hits.awk` also covers `head` and `grep -m`. `tests/readme.test.sh` runs `hits.awk` on itself only, so the suite-wide guard is still this branch's. Two definitions of "pipefail-safe" now exist; a legitimate future test with a quoted `| grep -q` in a message would fail falsely.
- F2 — non-blocking; implement's: `CONTRIBUTING.md:25` and `changelog.d/220.md` say the guard fails "any test that ends a pipeline in `grep -q`"; its own header lists misses (`|&`, `grep -e pat -q`, `xargs grep -q`, `command grep -q`, `egrep -q`/`fgrep -q`). None occurs in the suite.
- F3 — non-blocking; implement's: the negative control in the new sandbox case (`tests/sandbox.test.sh:1475-1479`) accepts any non-zero exit of `pin_setup hostile-raw a b`, not specifically the ignored-path refusal.
- F4 — non-blocking; plan's: the `tests/devcontainer.test.sh:1993` rewrite sits in a heredoc stub with no `pipefail`, so the original could not have flaked; it was rewritten only because the guard scans heredoc text. Behaviour is unchanged.
- F5 — non-blocking; plan's, for `/codeo:triage`: `live.test.sh`, `sync-main.test.sh` and `devcontainer.test.sh` run real `git` on scratch repositories without the isolation `sandbox.test.sh` now has, so a hostile global config can still change them. The issue names only `sandbox.test.sh`.
- F6 — blocking or not by Q2; the plan's if it is fixed here: `tests/home-guard.test.sh` failed at run 19 of the 20-run check (Q2).

No issue was filed by this pass (`/codeo:issue` runs in a home checkout).

## Outcome

### Round 1 — 2026-11-29

Graded base: cd4a786cf4cfeadc2cf15b956ca7bcbdbd1fbc4a
Behind: merged 2 commit(s) from origin/main before grading

Commands and their output are under `## Notes` (the round-1 evidence list) and in the sections above: `scope.sh` → `suite.shell=true`; build `true` exit 0; `bash tests/run.sh` → `all cases passed`; the 20-run check `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh` on `595e4cd` → `run 1 ok` … `run 18 ok`, then `run 19: failed: home-guard.test.sh`.

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `bash tests/run.sh` passes 20 times in a row under parallel load, and the `tests` check no longer needs a rerun for these causes | the 20-run loop of this pass | not met — run 19 of 20 failed on `tests/home-guard.test.sh`, which this branch did not touch; Q2 answered "fix it here". The second half (no rerun on CI) can only be seen on `main` after the merge |
| 2 | No test pipes a producer into `grep -q` under `pipefail` without capturing the output first | `tests/pipefail-safe.test.sh` (`all cases passed`) and a hand scan of `tests/*.sh` (0) | met |
| 3 | `tests/sandbox.test.sh` passes with a global excludes file that lists `.sbx` | `GIT_CONFIG_GLOBAL=<excludes listing .sbx> bash tests/sandbox.test.sh` → `all cases passed`; the case `pin_setup_ignores_a_global_excludes_file_listing_sbx` | met |
| 4 | The `live.test.sh` race has a recorded cause and a fix or a stated bound | `implement.md` Outcome and the comment above the case in `tests/live.test.sh`; `bash tests/run.sh` includes `live.test.sh` | met — the cause is recorded as the most probable, not a reproduced one |

**Documentation.** `CONTRIBUTING.md` `## Tests` and `changelog.d/220.md` match the code except F2; the plan's "one page moves" holds; no wiki module.

**Findings.**
- F1 — non-blocking; plan's. `tests/pipefail-safe.test.sh` duplicates, more weakly, `tests/fixtures/pipefail-safe/hits.awk` (#193); it flags a quoted `| grep -q` in a string or comment.
- F2 — non-blocking; implement's. `CONTRIBUTING.md:25` and `changelog.d/220.md` say "any test" where the guard has listed misses.
- F3 — non-blocking; implement's. The sandbox case's negative control accepts any non-zero exit (`tests/sandbox.test.sh:1475-1479`).
- F4 — non-blocking; plan's. The `tests/devcontainer.test.sh:1993` rewrite was needed only for the guard (a heredoc stub with no `pipefail`).
- F5 — non-blocking; plan's, for `/codeo:triage`. `live`, `sync-main` and `devcontainer` tests run real `git` without the isolation `sandbox.test.sh` has.
- F6 — blocking; plan's. `tests/home-guard.test.sh` failed at run 19 of the 20-run check. The only wall-clock assertion in it is "a 30 KB command is judged in 3 s" (`tests/home-guard.test.sh:318-322`); the file takes 3.3-3.5 s unloaded and one judgement took up to 2 s on one CPU with six busy loops. The failing assertion was not captured and the failure was not reproduced, so the cause is unconfirmed. The plan's footprint does not list `tests/home-guard.test.sh`, so only a new plan round can add it.

No issue was filed by this pass.

The environment is not configured, so there is no lease to release; the `skill:close` and `skill:init` leases stay with #220 until the merge.

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-11-29 — round 1 stopped at step 2: Q1 raised (overlap with #198) · cost: 0m · opus-5-5 276k in + 324k cached / 841 out
- 2026-11-29 — round 1 stopped at step 10: Q1 answered, Q2 raised (run 19 of 20 failed on home-guard.test.sh) · cost: 40m · opus-5-5 101k in + 2.1M cached / 24k out · sonnet-5-5 42k in + 6.6M cached / 11k out
- 2026-11-29 — round 1: back to /codeo:plan; criterion 1 not met (run 19 of 20 failed on home-guard.test.sh), 5 non-blocking findings · cost: 50m · opus-5-5 101k in + 2.1M cached / 24k out · sonnet-5-5 49k in + 8.3M cached / 18k out
