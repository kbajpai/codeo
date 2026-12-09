# Issue #294 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/294 |
| Branch | `feat/294-run-live-checks-post-merge` |
| Updated | 2026-12-09 |

## Where this stands

Round 2 is written: **clear — forward to `/codeo:close`**. No blocking finding; the only red check, `home-launch.test.sh`, is #338 and reproduces on the unmodified tree. Q1 and Q2 are answered.

## Questions

### Q1 — #322 also edits `docs/setting-up.md`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 294` printed `322	docs/setting-up.md` and `322	glob:docs/setting-up.md`. #322 (branch `docs/322-add-user-facing-github-wiki`, assignee kbajpai, step plan, waits on `/codeo:implement`) lists `docs/setting-up.md` in its footprint and has not changed it yet. This branch changes one sentence there (line 103, the hosts the live check has run on). #322's own footprint already records `beside #294 — docs/setting-up.md, one doctor-table row, edited last after a rebase (Q9)`: it plans one doctor-table row and to rebase over this branch. The two edits are on different lines.
**Options:** proceed and coordinate (`beside #322`; recommended, matching #322's own answer) · sequence after #322 · re-scope (drop the `docs/setting-up.md` sentence from this branch).

**Answer:**
Proceed and coordinate: `beside #322` (the engineer, 2026-12-09: "go with your picks"; the recommended option).

### Q2 — #268's live pool check was not run: run it, or record a deliberate descoping and file a follow-up?

**Why it matters:** #294's first acceptance criterion is "each checkbox above is ticked", and the #268 box ("the live pool check on a real Mac and in WSL2") is not ticked: `serve-live.sh` ran on both hosts without `--pool`, `--issue` or `--issue2`, so the pool and rotation checks and the real start were skipped. Task 5 was optional in the plan and was skipped in this session. `/codeo:close` opens the pull request with `Closes #294`, so as it stands #294 would close with that criterion unmet. What `/codeo:implement` does next turns on your answer.
**Options:** record the descoping on #294, file a follow-up issue for the pool rotation check (it also needs the Mac's `Permission denied (publickey)` to `linux` explained, F3) and tick the #268 box with "partly: see #<follow-up>" (recommended) · run Task 5 first, on the three hosts, before the pull request · leave #294 open after the merge (the pull request then would not say `Closes #294`).

**Answer:**
Record the descoping on #294, file a follow-up issue for the pool rotation check (including the Mac's `Permission denied (publickey)` to `linux`, F3) and tick the #268 box with "partly: see #<follow-up>" (the engineer, 2026-12-09: "go with your picks"; the recommended option). Filing the follow-up and editing #294 are outward-facing and are done by `/codeo:implement` at the engineer's go-ahead in that step.

## Notes

- 2026-12-09 — `overlap.sh 294` printed: `322	docs/setting-up.md` and `322	glob:docs/setting-up.md`.

## Outcome

### Round 1 — 2026-12-09

Step 2: `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main`, exit 0.
Graded base: 7e94a82b6d38c81766338967be84df17273f55de
`overlap.sh 294` (after Q1) → nothing, exit 0; `overlap.sh --outside 294` → nothing, exit 0 (the branch's changes are inside the footprint). `git diff origin/main...HEAD --stat`: 8 files, +648/-5: the four `.codeo/294/*.md` records, the plan, `.devcontainer/README.md`, `docs/quickstart.md`, `docs/setting-up.md`. `scope.sh origin/main HEAD`: `scope: suite shell needed for unclassified paths: .codeo/294/{implement,init,issue,plan}.md` and `suite.shell=true`, exit 0; no `deploy=` line (no environment configured).
Step 3: build for the `shell` suite is `true` → exit 0.
Step 4: `bash tests/run.sh` → exit 1: `=== FAIL: home-launch.test.sh` / `FAIL t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind` / `failed: home-launch.test.sh`. The same failure reproduces on the unmodified tree (the implementer stashed the diff and ran it) and is filed as #338. `bash tests/host-launch.test.sh`, which pins the wording the diff edits, passes.
Step 6: no `qc/invariants-extra` or `qc/wiki-rules` overlay (exit 3); no invariants file, no wiki module.
Step 7: independent review by an opus reviewer (`QC review:`), given the issue text and acceptance criteria and the diff, not `implement.md`: no Critical; three Important and three Minor, classified below. Its verdict: With fixes.

Findings:
- **F1 — blocking, `/codeo:implement`'s.** `.devcontainer/README.md:345` now contradicts itself: it still says `codeo home` "is the one command that was run there" on a Mac over SSH, and the sentence the diff added says `codeo go` was run on a real Mac in an SSH session. The diff made the page say something untrue. Fix: name both commands (or limit the first sentence to the credential-helper error).
- **F2 — blocking, `/codeo:implement`'s (by Q2).** The #268 box and acceptance criterion 1 are unmet: the pool and rotation checks never ran. Q2 settled it: record the descoping on #294, file a follow-up issue for the pool rotation check (with the Mac's `Permission denied (publickey)` to `linux`, F3) and tick the #268 box with "partly: see #<follow-up>".
- **F3 — blocking, `/codeo:implement`'s.** The Mac run's `FAIL ping answers serve: ok` includes `home-launch: linux: kbajpai@linux.lan: Permission denied (publickey).`, which #334 does not cover (#334 is the stale `local: serve: ok` wording). The issue says each defect found is its own issue; this one is neither filed nor explained. Fix: file it (with `/codeo:issue`, at the engineer's go-ahead) or record the explanation that it is expected.
- **F4 — non-blocking.** `.devcontainer/README.md:385`: "a start requested through the pool from a Linux home container has run an issue's container there" then "a pool rotation that ends on the Mac … not verified" read as contradictory; name what is unverified (the rotation check of `serve-live.sh`, or a second start rotating onto the Mac).
- **F5 — non-blocking.** `.devcontainer/README.md:345`: "runs nothing else" goes past what was observed (only the printed message was captured), and "in an SSH session" is inferred from "no GUI session". Reword to what was seen.
- **F6 — non-blocking.** `/codeo:doctor` was replaced by `scripts/doctor.sh` and `image-check.sh` and `sshd` was installed only for the WSL2 run; both are disclosed in the issue comments. No change needed.
- **F7 — non-blocking, `/codeo:implement`'s.** `implement.md`'s Outcome says "four boxes ticked" where five are (three Key Requirements and two acceptance criteria); correct it in the next round.
- **F8 — non-blocking, neither skill's.** The suite is red on `home-launch.test.sh` in this dev container with or without the diff; filed as #338.
- **F9 — non-blocking, neither skill's.** `docs/quickstart.md:168` still states that a clone off the base branch builds from the remote, which #337 shows does not hold on WSL2; filed as #337, a fix is out of scope.

Criteria (`init.md`), one row each:

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each checkbox above is ticked with the command output or a link to the defect issue it produced | the issue body on GitHub: the #268 box and this criterion are unticked | not met — F2; Q2 settles how to close it |
| 2 | The macOS and WSL2 statements in the docs match what was observed | the diff of `.devcontainer/README.md`, `docs/setting-up.md`, `docs/quickstart.md` against the comments on #294 | not met — F1 leaves `.devcontainer/README.md:345` contradicting itself, and F4/F5 over-state; the other added sentences match |
| 3 | The footprint decision is recorded | the comment "Footprint decision (2026-12-09)" on #294 with the evidence and #334-#338 | met |

Q1 and Q2 are answered above. F1, F2 and F3 are blocking; the round sends back to `/codeo:implement`: fix F1, F4, F5 and F7 in the README and the outcome text; file the follow-up of Q2 and the Mac `Permission denied (publickey)` defect of F3 with `/codeo:issue` at the engineer's go-ahead and record both numbers on #294; then record the descoping on #294 and tick the #268 box as Q2 says, with the engineer's go-ahead for each write to #294.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-09

Step 2: `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main`, exit 0.
Graded base: 7e94a82b6d38c81766338967be84df17273f55de
`overlap.sh 294` → nothing, exit 0; `overlap.sh --outside 294` → nothing, exit 0. `git diff origin/main...HEAD --stat`: 9 files, +735/-5 (the `.codeo/294` records, the plan, `.devcontainer/README.md`, `docs/quickstart.md`, `docs/setting-up.md`). `scope.sh origin/main HEAD`: `suite.shell=true` (the dossier files are unclassified paths), exit 0; no `deploy=` line, no environment configured.
Step 3: the `shell` suite's `build` is `true` → exit 0.
Step 4: `bash tests/run.sh` → exit 1, only `=== FAIL: home-launch.test.sh` / `FAIL t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind` / `failed: home-launch.test.sh` (#338: the same failure on the unmodified tree, and the test passes alone). `bash tests/host-launch.test.sh` → `all cases passed`; `bash tests/readme.test.sh` → `all cases passed`; the literal `not verified` is still in `.devcontainer/README.md`.
Step 6: no `qc/invariants-extra` or `qc/wiki-rules` overlay; no invariants file, no wiki module. Documentation: the pages the diff touches are `.devcontainer/README.md`, `docs/setting-up.md`, `docs/quickstart.md`; the reviewer and this pass found no sentence in them that the comments on #294 contradict, and none with an issue number or "now".
Step 7: a fresh opus reviewer (`QC review:`), given the acceptance criteria and the diff but not `implement.md`: no Critical, no Important, four Minor. Its assessment, quoted: "Ready to merge? Yes."

The round-1 findings are recapped, not raised again: F1 (blocking in round 1) — fixed by e94dc36 (`.devcontainer/README.md:345` no longer claims `codeo home` was the one command run); F2 (blocking in round 1) — the #268 pool check is moved to the follow-up #339 and recorded on #294, as Q2 settled; F3 (blocking in round 1) — the Mac's `Permission denied (publickey)` is in #339; F4 and F5 — fixed by e94dc36; F7 — corrected in `implement.md` round 2; F6, F9 unchanged. Every failure the runs showed is filed or explained: #334-#339.

Findings of this round, all non-blocking:
- **G1 — non-blocking, neither skill's.** The #268 box on #294 is ticked "partly … moved to #339"; a reader scanning ticked boxes may read it as done. Q2 chose this, #339 carries the remaining work, and the note is on the line.
- **G2 — non-blocking, `/codeo:triage`'s.** The fresh `/codeo:init` of #332 and then #333 both landed on `studio`; the pool before the runs listed only `studio` (`implement.md`), so this is probably expected, but neither #339 nor the comments say so. One line on #339 would.
- **G3 — non-blocking, neither skill's.** "has run" in `.devcontainer/README.md:385` and `:386` is literally true while each run had a FAIL (the stale checks of #334, and on the Mac the `linux` refusal of #339); wording nuance only.
- **G4 — non-blocking, neither skill's.** `/codeo:doctor` and `rulesets.sh apply` were substituted (`scripts/doctor.sh`; #310 had applied the rulesets), disclosed on #294.
- **G5 — non-blocking, neither skill's.** `bash tests/run.sh` is red on `home-launch.test.sh` with or without this change: #338.

Criteria (`init.md`), one row each:

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each checkbox above is ticked with the command output or a link to the defect issue it produced | `gh api repos/kbajpai/codeo/issues/294 --jq .body` has no `[ ]` left; the comments on #294 carry the outputs, #334-#339 the defects | met — the #268 box is ticked "partly" with #339 as the link for the remainder, as Q2 settled (G1) |
| 2 | The macOS and WSL2 statements in the docs match what was observed | the diff of `.devcontainer/README.md:345`, `:385`, `:386`, `docs/setting-up.md:103`, `docs/quickstart.md:168` against the comments on #294 | met |
| 3 | The footprint decision is recorded | the "Footprint decision (2026-12-09)" comment on #294 | met |

No issue was filed in this pass. No shared environment is configured, so there is no lease to check or release.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-09 — round 1 stopped at step 2: Q1 raised · cost: codeo 1.1.0 · 0m · opus-5-5 271k in + 309k cached / 949 out
- 2026-12-09 — round 1 paused at step 10: Q2 raised after the checks and review · cost: codeo 1.1.0 · 5m · opus-5-5 66k in + 479k cached / 8k out · sonnet-5-5 31k in + 2.1M cached / 4k out
- 2026-12-09 — round 1 written: back to /codeo:implement (F1-F3 blocking) · cost: codeo 1.1.0 · 0m · sonnet-5-5 1k in + 314k cached / 658 out
- 2026-12-09 — round 2 written: clear · cost: codeo 1.1.0 · 5m · opus-5-5 415k in + 1.5M cached / 14k out
