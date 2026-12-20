# Issue #362 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/362 |
| Branch | `feat/362-spike-record-how-antigravity-agy` |
| Updated | 2026-12-19 |

## Where this stands

All ten plan tasks are built and reviewed (task review, fix rounds, a final whole-branch review: clean). The branch builds (suite `shell`, build `true`). One overlap question is open (Q1) and the step stops on it; nothing else is open. The Task 9 interactive capture was run by the engineer in the container terminal and is recorded.

## Questions

### Q1 — #342 lists `tests/fixtures/agy/**`; this branch adds its own `spike-*` files there. Proceed and coordinate, sequence after #342, or re-scope?

**Why it matters:** `overlap.sh 362` prints these paths as shared with #342 (branch `feat/342-run-agy-throwaway-second-os`, assignee kbajpai, step qc, latest verdict "round 5 — back to /codeo:plan"): tests/fixtures/agy/spike-claude-result.txt, tests/fixtures/agy/spike-claude-sample.json, tests/fixtures/agy/spike-env-result.txt, tests/fixtures/agy/spike-hooks-result.txt, tests/fixtures/agy/spike-hooks-stdin-postinvocation.json, tests/fixtures/agy/spike-hooks-stdin-posttooluse.json, tests/fixtures/agy/spike-hooks-stdin-preinvocation.json, tests/fixtures/agy/spike-hooks-stdin-pretooluse.json, tests/fixtures/agy/spike-hooks-stdin-sessionstart.json, tests/fixtures/agy/spike-hooks-stdin-stop.json, tests/fixtures/agy/spike-plugins-result.txt, tests/fixtures/agy/spike-skills-result.txt, tests/fixtures/agy/spike-transcripts-result.txt, tests/fixtures/agy/spike-transcripts-shape.txt. #342's footprint is the glob `tests/fixtures/agy/**`; this branch only adds new `spike-*` files in that directory, so no file is edited by both. The one file both touch is `tests/fixtures/agy/README.md` (this branch adds rows and a section), already answered as *beside #342* at plan Q7 and in #342's qc Q1 ("beside #362 — docs/review-engine.md, tests/fixtures/agy/README.md"); `docs/review-engine.md` is the same (plan Q8). Step 2a's merge of origin/main was clean (3 commits, none changing a file this branch changes).
**Options:** *proceed and coordinate* (my recommendation: new files only, the two shared pages already coordinated) · *sequence after #342* · *re-scope*.

**Answer:**
Proceed & Coordinate

## Outcome

Built from `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362.md`, all ten tasks, each with a task review and fix rounds, then a clean final whole-branch review.

- **Capture:** `tests/fixtures/agy/spike-capture.sh <item|all|transcripts-interactive [--skip]>` with items plugins, hooks, env, skills, transcripts, claude. It refuses when signed out, isolates global installs under a temporary `HOME`, runs every signed-in `claude` call under a temporary `CLAUDE_CONFIG_DIR`, retries once, and records `not-recorded` (never a negative) for a failed or timed-out probe.
- **Fixtures (real):** `spike-{plugins,hooks,env,skills,transcripts,claude}-result.txt`, `spike-hooks-stdin-<event>.json` (six), `spike-claude-sample.json`, `spike-transcripts-shape.txt`. The interactive line was recorded by the engineer in the container terminal (gap 137 s, approval wait not covered).
- **Test:** `tests/agy-spike-fixtures.test.sh` (plain bash, offline stubs, watchdog timeouts, pins fixture shapes and the findings document).
- **Documentation:** `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md` (A1-A16 verdicts, five recommendations, what could not be recorded); `tests/fixtures/agy/README.md` (a row per fixture, `## The spike capture`); one sentence in `docs/review-engine.md`; `changelog.d/362.md`.
- **Build:** suite `shell`, build `true`: exit 0. No environment is configured (no lease, no redeploy check).
- **Whole suite (for QC's information, not graded here):** `bash tests/run.sh` exits 1 on one case only, `review.test.sh run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, wanted 15), which fails identically on a clean `origin/main`.
- **Overlap:** Q1 answered *Proceed & Coordinate* (#342 lists `tests/fixtures/agy/**`; this branch adds only new `spike-*` files there). Step 2a merged `origin/main` cleanly (3 commits, none touching this branch's files).
- **Deviations from the plan:** helpers `mk_probe_plugin` and `mk_hook_script` added; Task 9's prompts are tool-free and the wait is the measured gap; "multi-model docs" is `rewrite`, not `drop`, after review showed `modelName`/transcript `model` exist; one scratch report committed by mistake and untracked in a later commit. During Task 7 a probe wrote one plan file into the real Claude config dir; it was deleted and every signed-in `claude` call now uses a temporary config dir.
- **Documentation pages changed:** the findings document, `tests/fixtures/agy/README.md`, `docs/review-engine.md`.
- **Deferred minors:** recorded in the SDD ledger and reported in the chat hand-off; none judged must-fix by the final review.

### Round 2 — 2026-12-19
(send-back from qc.md round 1)

Step 2a merged `origin/main` (1 commit, no file this branch changes); `overlap.sh 362` printed nothing. Each QC finding was checked against the code and fixtures before acting.

- **F1 (blocking) — fixed.** Findings A12 is `not recorded` ("not rejected" recorded, "ignored" not); A13 stays `confirmed` and now says what it rests on (the `/superpowers:using-superpowers` run, the `superpowers` install, `/spike-probe:probe`, the chain), that plain `/probe` ran its script with nothing expanded, and that `/codeo:qc` itself is not recorded.
- **F2 (blocking) — fixed.** "What could not be recorded and why" gains native discovery and claude-side loading (`claude-dual-discovery` is `claude plugin validate` only); A2's Verdict cell is `not recorded`, its text opens with "validates under both agy and claude (exit 0 each); coexistence in discovery and loading not recorded".
- **Non-blocking fixed:** F3 (README retry wording matches `probe_rc`), F4 (the cut `events-offered` and `stdin-pretooluse` lines disclosed), F5 ("2 of 3 model-response lines"), F8 (`cleanup()` also removes `<uuid>.db-wal`/`.db-shm`, with a test), F10 (default-run hooks/skill finding stated directly in A16 and the symmetric-review recommendation), F11 ("agy transcripts" is `rewrite`), F12 (a stub `claude` on `PATH` for the whole spike test), F13 (README line on discarded refreshed credentials).
- **Deferred, stated in the findings' capture limits (each needs a live re-capture): F6** (plan-mode target directory), **F7** (fixed-text `cleanup:` values), **F9** (interactive line carries the transcripts run's version and date).
- **Pins:** every A1-A16 Verdict cell is exactly one of confirmed / different / not possible / not recorded; A2 and A12 are `not recorded`; wording pins for the other changes.
- **Build:** suite `shell`, build `true`: exit 0. The spike test (`bash tests/run.sh agy-spike-fixtures`) printed "all cases passed", shellcheck on both scripts is clean and `tests/pipefail-safe.test.sh` passes (implementer's run; QC grades the suites). No environment is configured.
- **Documentation pages changed:** the findings document and `tests/fixtures/agy/README.md`.
- **Deviations from the plan:** none.

### Round 3 — 2026-12-20
(send-back from qc.md round 2)

Step 2a: the branch already contained `origin/main`; `overlap.sh 362` printed nothing. Each QC finding was checked against the findings document, README and fixtures before editing.

- **F13 (blocking) — fixed.** `spike-capture.sh:270` installs the dual layout and `install-dir` records its hook firing; A1 now says the dual layout was installed, listed and fired (root-only was only validated), and A2 says agy did install it while native discovery and claude loading stay not recorded. The Recommendations line no longer cites "(A1, A2)" for the layout holding (F17).
- **F14 (blocking) — fixed.** "What could not be recorded and why" gains a bullet that hook output and failing/invalid behaviour were probed on `PreToolUse` only (time-box); A8 says so.
- **F15 (blocking) — fixed.** README: `~/.gemini/config/` is not written by the install/uninstall/enable/disable/import subcommands; `--print` and `-i` runs use the real `HOME` and are not checked.
- **Non-blocking fixed:** F18 (`--bare` cause not recorded, in A16 and the `--bare` bullet), F19 (`--disallowedTools` listed as not recorded), F20 (A5 counts six samples, five key lists), F22 (README names `transcripts-interactive --skip`), F23 (A2 repeat and A13 sentence tidied).
- **Not changed:** F16 is the plan's accepted fourth verdict `not recorded` (findings line 16), to be noted in the pull request; F21 (cut result values) is already disclosed in the capture limits and needs a live re-capture (`rec_long` on the next run).
- **Build:** suite `shell`, build `true`: exit 0. `bash tests/run.sh agy-spike-fixtures` printed "all cases passed" (the A2 wording pin kept its required opening).
- **Documentation pages changed:** the findings document and `tests/fixtures/agy/README.md`. No code or fixture changed.
- **Deviations from the plan:** none.

### Round 4 — 2026-12-20
(send-back from close.md round 2)

Step 2a: the branch already contained `origin/main`; `overlap.sh 362` printed nothing. The finding (CI failure on #504, `agy-spike-fixtures.test.sh` case "scrub leaves no /home/ or code_challenge= and shows <root>") held: reproduced with `HOME=/home/runner`, where `/home/dev/y` came out unscrubbed.

- **Cause confirmed.** In `scrub`, `-E` came after the first expressions; GNU sed reads each `-e` in the mode in force at that point, so the generic `/(home|Users)/`, `/var/folders/` and `/tmp/` rules and the later uuid rule ran as basic regex for the first of them. It passed locally only because `HOME` is `/home/dev`.
- **Fixed.** `scrub` in `tests/fixtures/agy/spike-capture.sh` is now two passes: the known paths and the challenge rule as basic regex, then `sed -E` first for the generic rules and the uuid rule. `scrub_case` in `tests/agy-spike-fixtures.test.sh` runs with `HOME=/home/other` and checks `/home/`, `/Users/`, `/tmp/`, the challenge and a uuid are all gone and `<root>`, `<home>`, `<tmp>`, `<id>` are present, so the generic rule is exercised.
- **Checked.** Run by hand with `HOME=/home/other` and `HOME=/home/dev`, both print `<root>/x <home>/y <home>/z <tmp> <challenge> <id>`. `shellcheck` on both files is clean and `bash tests/run.sh agy-spike-fixtures` printed "all cases passed". No committed fixture changes (the earlier fixtures were already scrubbed by the `$HOME` and work-directory rules).
- **Build:** suite `shell`, build `true`: exit 0.
- **Documentation pages changed:** none. **Deviations from the plan:** none.
- **Not done here:** the macOS job on #504 had not finished when the round started; if it fails for another reason it comes back as a new round.

## Log


- 2026-12-19 — Q1 raised (overlap with #342 at the hand-off check) · cost: codeo 1.4.0 · 416m · sonnet-5-5 2.6M in + 88.8M cached / 671k out · time: model 392m35s · tools 17m44s · network 0m03s · engineer 5m58s · idle 0m00s · wall 416m20s · on linux-x86_64
- 2026-12-19 — implemented: all ten tasks built and reviewed, build ok · cost: codeo 1.4.0 · 418m · sonnet-5-5 2.6M in + 90.1M cached / 676k out · time: model 393m06s · tools 17m59s · network 0m06s · engineer 6m45s · idle 0m00s · wall 417m56s · on linux-x86_64
- 2026-12-19 — round 2 (send-back from qc round 1): F1-F5, F8, F10-F13 fixed, F6/F7/F9 deferred, build ok · cost: codeo 1.4.0 · 14m · sonnet-5-5 185k in + 6.5M cached / 34k out · time: model 14m03s · tools 0m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 14m22s · on linux-x86_64
- 2026-12-20 — round 3 (send-back from qc round 2): F13-F15 fixed, F18-F20, F22, F23 fixed, F16/F21 left, build ok · cost: codeo 1.4.0 · 5m · sonnet-5-5 150k in + 1.4M cached / 5k out · time: model 0m40s · tools 4m10s · network 0m01s · engineer 0m00s · idle 0m00s · wall 4m51s · on linux-x86_64
- 2026-12-20 — round 4 (send-back from close round 2): scrub generic rules made extended-regex, test uses a different HOME, build ok · cost: codeo 1.4.0 · 3m · sonnet-5-5 19k in + 1.2M cached / 4k out · time: model 0m25s · tools 2m16s · network 0m03s · engineer 0m00s · idle 0m00s · wall 2m44s · on linux-x86_64
