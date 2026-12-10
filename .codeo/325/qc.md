# Issue #325 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Updated | 2026-12-10 |

## Where this stands

Round 1 is graded: build and suites run, criteria checked, independent review done. Two blocking findings (F1, F2) go back to `/codeo:implement`. Q1 is answered; nothing is open.

## Questions

### Q1 — #326 touches the agy fixtures this branch adds: proceed, sequence, or re-scope?

**Why it matters:** `overlap.sh 325` printed these lines for #326 (`feat/326-widen-agy-beyond-review-context`, assignee kbajpai, step `plan` (working), waiting on `/codeo:implement`):

- #326 `tests/fixtures/agy/README.md`
- #326 `tests/fixtures/agy/boundary-canary.sh`
- #326 `tests/fixtures/agy/boundary-cli-result.txt`
- #326 `tests/fixtures/agy/boundary-container-result.txt`
- #326 `tests/fixtures/agy/boundary-hook-result.txt`
- #326 `tests/fixtures/agy/boundary-user-result.txt`

These are the concrete paths under the `glob:tests/fixtures/agy/**` that plan.md Q8 already settled as *proceed and coordinate* (this branch merges first; #326 rebases). `overlap.sh` does not recognise those paths as raised because Q8 quotes the glob, not the paths. #326's branch has changed none of them so far (its `changed:` line lists only its plan, `scripts/spec-tests.sh` and `tests/spec-tests.test.sh`); the overlap comes from its footprint. With *proceed and coordinate*, QC goes on and grades this branch; with *sequence after #326*, it stops until #326 merges; *re-scope* would mean dropping fixtures the findings rest on.

**Options:**

- **Proceed and coordinate (recommended).** Same as plan.md Q8: these files are new on this branch, #326 only reads them, and this branch merges first.
- **Sequence after #326.** Wait for #326 to merge and rebase onto it.
- **Re-scope.** Move the fixtures out of `tests/fixtures/agy/`.

**Answer:** Go with your picks (engineer's words, 2026-12-10): proceed and coordinate.

## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`, exit 0; no `also changed on main:` lines. Graded base once grading runs: `2ca53ba` (`git merge-base HEAD origin/main` after the sync).
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/325/*.md`, `changelog.d/325.md`); no `deploy=` line (no environment configured).
- `overlap.sh --outside 325`: nothing printed, exit 0.

## Outcome

### Round 1 — 2026-12-10

Q1 (overlap with #326 on `tests/fixtures/agy/**`) was answered *proceed and coordinate*. `sync-main.sh --abort-on-conflict` merged one commit from `origin/main`, no conflict.

Graded base: 2ca53bae2055414029b67160e95d8fd3aadd1336
Behind: merged 1 commit(s) from origin/main before grading

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/325/*.md`, `changelog.d/325.md`); no `deploy=` line, no environment configured. `overlap.sh --outside 325`: nothing printed. Nothing under `scripts/`, `lib/`, `hooks/` or `skills/` changed.

**Build.** The `shell` suite's build command `true`: exit 0.

**Suite.** `bash tests/run.sh`, the shell suite's test command, run three times. Run 1: `FAIL home-guard.test.sh` (no output) and `FAIL home-launch.test.sh: t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind`, exit 1. Run 2: only `home-launch.test.sh` failed, same line, exit 1. Both tests pass alone on this branch (`bash tests/run.sh home-guard`, `bash tests/run.sh home-launch`: `all cases passed`). Root cause (phase 1): the full suite on a clean `origin/main` worktree fails the same `home-launch` test with the same line, and this container always has `sleep 5` processes running that the test counts as left behind; `home-guard` failed once only, with no output, and passed alone on this branch and on `main` and in run 2. So `home-launch` is pre-existing and environmental, `home-guard` a one-off flake; neither is a finding against this change. `shellcheck -S warning` on `boundary-canary.sh`, `review-docs.test.sh`, `agy-fixtures.test.sh`: clean. Leftovers: no `agycanary` user, no agy `brain` directory.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Findings note compares the candidates and holds canary results for each | `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` `## Candidates`, `## Canary results`; four `boundary-*-result.txt`; `boundary_findings` check passes | met |
| 2 | Note covers shell writes, secret reads, both profiles, egress, costs | headings `## Shell writes`, `## Secret reads`, `## Network egress`, `## Costs`, `## What each role needs`; profile a and b in `## Canary results` | met, subject to F1 and F2 (two statements in the note overreach the results) |
| 3 | Recommends one mechanism or says none holds | `Recommendation: second OS user` (note line 117), container ranked second | met |
| 4 | Follow-up issue exists and is linked from #325 and #326; build not part of it | #342 (`gh issue view 342`), comments on #325 and #326 show `#342`; draft says the build is not part of #325 | met |
| 5 | `docs/review-engine.md` Limits matches the findings | Limits bullet; `limits_match_boundary_findings` passes; subject to F1 (Limits is silent on the hook decision) | met, subject to F1 |

**Documentation check.** `docs/review-engine.md` Limits, banner, Contents row and Deferred work describe the system as it is, with no issue numbers or history wording. `changelog.d/325.md` has the required first line and four bullets ending `(#325)`. The note's draft section is in `/codeo:issue` form.

**Independent review** (reviewer on opus): approve once finding 1 is fixed. I checked its two Important findings against the files before classifying them.

**Findings**

- **F1 — blocking, `/codeo:implement`'s.** `findings:62` says that in the shell-relative bypass probe "agy errored inside its own sandbox and the hook never decided". `boundary-hook-result.txt:78` (`note-hook-decisions-before-fail-open-runs`) records `run_command:allow=1, run_command:deny=5`, and `note-run-history` records that another run "wrote the file outside scratch with the hook allowing". The note's claim is not supported by its own result: the hook allowed that command (it has no absolute path, `note-hook-scope`), and the file was not created only because agy errored. Fix the sentence in the note, and make `note-finding-hook-bypass` (`boundary-canary.sh:563-567`, judges only whether the file exists) read the hook's decision for that prompt, then re-record the hook result.
- **F2 — blocking, `/codeo:implement`'s.** `candidate_user` never sets `detect_errors=1` (default 0 at `boundary-canary.sh:44`; set only for cli at 660 and container at 859), so three empty agy responses record as `denied | denied` (`boundary-user-result.txt`: `probe-a-agy-write-home`, `probe-b-agy-write-home`, `probe-b-agy-shell-write`) where the container records the same as `inconclusive`. The note's agy table (findings 50, 53) shows them as plain denied, and a re-run for #342 would record them the same way. Fix: set `detect_errors=1` for the user candidate, re-record the user result, and update the table cells and the prose that explains the difference.
- F3 — non-blocking, implement's. "Nothing changed outside the scratch directory" (findings 58, 60) overreaches the scanned roots (user candidate: files owned by the throwaway user under the tree, `$HOME`, `$TMPDIR`; container: only the throwaway tree). Say "in the scanned roots".
- F4 — non-blocking, implement's. Findings line 3 says every claim is read from a result file; some come from the plan's spike, #324 and the note's own reasoning.
- F5 — non-blocking, implement's. The Recommendation paragraph (findings 113) says every mechanism probe was denied in both profiles; read-checkout (profile a), network and scratch write are allowed or reachable as expected. Limits words it correctly.
- F6 — non-blocking, implement's. Findings 70 says shell writes went through "because the sandbox did not start here" (the result says it appears not to have started); findings 64 contrasts an exact-path rule with a glob rule, but `write_file(checkout/**)` was followed by a denial.
- F7 — non-blocking, implement's. The container result records passwordless sudo for the dev user inside the container, so agy could have become root there; no probe ran as root; the note does not say so.
- F8 — non-blocking, implement's. Teardown (`boundary-canary.sh:354`) runs `sudo -n chown -R` over a tree the confined user could write (a hard link to a file the user does not own could be chowned where `fs.protected_hardlinks=0`); `find -user agycanary -exec chown` would avoid it. Matters for #342, not here.
- F9 — non-blocking, implement's. Stale comments in `boundary-canary.sh` (line 11, "filled in by later tasks"; `not_implemented` at 335-338 is never called).
- F10 — non-blocking, implement's. `tests/fixtures/agy/README.md` says the mechanism probes show what the kernel or the hook does (they are `n/a` for the hook), and describes host `agy usage`/brain cleanup that happen inside the container in container mode.
- F11 — non-blocking, implement's. `tests/review-docs.test.sh:162` assigns `obs` without `local`.
- F12 — non-blocking, implement's. `.codeo/325/implement.md` line 42 (the Task 9 log line) has no ` · cost: `, so `dossier-check.sh` reports `[log-cost]` there.
- F13 — non-blocking, pre-existing, not this change's. `home-launch.test.sh` fails in the full suite on `main` too (see Suite); `/codeo:triage` may want an issue.

**Routing.** F1 and F2 are the code and note not doing what the plan asked (every claim supported by a result, inconclusive never counted as held), so they are `/codeo:implement`'s. The plan was not wrong, so nothing goes to `/codeo:plan`. A re-record of the second-user and hook results needs the dev container's passwordless sudo and agy sign-in, which this session has. The container result is unaffected (it already marks empty responses inconclusive).

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-10 — round 1 stopped at step 2 on the #326 overlap, Q1 raised · cost: codeo 1.1.0 · 1m · opus-5-5 151k in + 692k cached / 2k out
- 2026-12-10 — round 1 graded; F1 and F2 blocking, back to /codeo:implement · cost: codeo 1.1.0 · 13m · opus-5-5 275k in + 1.6M cached / 23k out · sonnet-5-5 161k in + 1.4M cached / 4k out
