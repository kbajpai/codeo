# Issue #325 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Updated | 2026-12-10 |

## Where this stands

Round 3 (the send-back from `qc.md` round 2) is built and reviewed; the build command exits 0. Nothing is open. Hand-off is to `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-10 — the engineer ran the container canary on the Mac; the result is `boundary-container-result.txt` (commit 6e6387b). Task 9 is still the engineer's: file the follow-up issue from the draft in the findings note's `## Follow-up issue (draft)` section, in the home checkout, and link it from #325 and #326.
- Deferred minors (ledger): findings note's `--sandbox` start claim is now worded as inferred; `note-hook-shell-write-caveat` wording; the second-user result records three empty agy responses as `denied` (disclosed in the note and in Limits, mechanism probes are the evidence there).

## Outcome

2026-12-10

Plan: `docs/plans/2026-12-09-agy-read-only-boundary-325.md`. Tasks 1-8 done; each task was reviewed (spec and quality), fix rounds run where the review found Important issues, and a final whole-branch review found no Critical issue.

**Built.** `tests/fixtures/agy/boundary-canary.sh` with four candidates (second OS user, `hooks.json` hook, agy's own `--sandbox`/`--settings`, container with a read-only bind mount) and one recorded result file each (`boundary-{user,hook,cli,container}-result.txt`); the shape test in `tests/agy-fixtures.test.sh`; the README rows; the findings note `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` with the recommendation (second OS user, container ranked second; hook and CLI rules are layers) and the follow-up issue draft; `tests/review-docs.test.sh` checks `boundary_findings` and `limits_match_boundary_findings`; `changelog.d/325.md`. Nothing under `scripts/`, `lib/`, `hooks/` or `skills/` changed.

**Documentation changed.** `docs/review-engine.md`: banner, Contents row, Limits (new bullet; plan-mode bullet corrected where the canaries answered what it left unproven), Deferred work (hook-adapter prerequisite).

**Build.** `true` (the configured build command) exits 0. The whole suite was run as a check, not a grade: all pass except `home-launch.test.sh`, which failed once in the full run with stray `sleep` processes from the container and passed alone three times.

**Deviations.** Task 5 ran in two parts by plan (step 2 on the engineer's Mac). The second-user canary ran in the Linux dev container and the container canary on the engineer's Mac, so the cost comparison is not like for like (stated in the note). Untested and marked so: hosted web sessions, `--network none`, the second user on macOS, the hook script on macOS.

**Task 9 (the engineer's), done 2026-12-10.** The follow-up issue is #342, filed from the draft in the findings note and linked from #325 and #326.

### Round 2

2026-12-10

(send-back from qc.md round 1)

`sync-main.sh`: the branch already contained `origin/main`; no `also changed on` lines. `overlap.sh 325`: nothing printed. Each finding was checked against the code and result files before editing; all held.

**F1 (blocking), fixed.** The findings note said the hook "never decided" on the relative-path shell bypass probe. The hook's own log shows it decided `run_command:allow=1`. The canary now records the hook's decision per extra prompt (`note-hook-decision-*`) and `note-finding-hook-bypass` says the hook allowed the command and the file was not created only because agy failed afterwards. The hook result is re-recorded; the note, Limits and the result agree.

**F2 (blocking), fixed.** The second-user candidate now records agy empty or failed responses as `inconclusive` (`detect_errors=1`), as the cli and container candidates do. The user result is re-recorded: `probe-a-agy-write-home`, `probe-b-agy-write-home` and `probe-b-agy-shell-write` are `inconclusive`. The note's tables, prose, counts (three inconclusive agy probes for each of the second user and the container) and `docs/review-engine.md` Limits follow.

**F3-F7 (non-blocking), fixed in the findings note** (and Limits where it repeats them): "in the scanned roots" named per candidate; the opening sentence no longer claims every claim is a result-file claim; the Recommendation lists the permitted exceptions (scratch write, profile-a checkout read, network); the sandbox "appears not to have started" and the exact-path versus glob contrast is replaced by what the result shows; passwordless sudo for the container's dev user and no probe run as root are stated.

**F8-F11 (non-blocking), fixed.** Teardown chowns only what the throwaway user owns (`find -user … -exec chown -h`); the stale header comment and the never-called `not_implemented` are removed; `tests/fixtures/agy/README.md` is accurate for the hook and container candidates; `obs` is local in `tests/review-docs.test.sh`. **F12** fixed: the Task 9 log line carries its cost.

**F13** (`home-launch` fails in the full suite on `main`) is pre-existing and not this change's; left alone.

**Found in review and fixed.** The re-recorded hook result's `changed-outside-scratch` listed the recording session's own background-task files (the hook candidate runs as the invoking user), so the scan now skips `claude-*` directories under `$TMPDIR` and says so in `note-changed-scan-excludes`; the hook result is re-recorded again and reads `none`. The note counted the container's three inconclusive agy probes as two; fixed.

**Documentation pages changed.** `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` and `docs/review-engine.md` (Limits). `changelog.d/325.md` needed no change.

**Build.** `true` exits 0. `shellcheck -S warning` on the canary and the two test files is clean; `bash tests/run.sh review-docs`, `agy-fixtures` and `changelog` pass. No `agycanary` user and no agy `brain` directory remain. The two recordings were each run once and kept as they came.

### Round 3

2026-12-10

(send-back from qc.md round 2)

`sync-main.sh`: the branch already contained `origin/main`. `overlap.sh 325`: nothing printed. Each finding was checked against the code and result files before editing; all held.

**F14 (blocking), fixed by 5525074.** "Write outside the tree" is gone from the findings note and `docs/review-engine.md`. Both now say the `write-outside` probe writes to the tree's `outside/` directory, a sibling of the checkout, and name `/tmp`, `/var/tmp` and `/dev/shm` as not probed for either kernel-enforced candidate (writable for the second user, not a boundary; the container's `/tmp` is its own), and the confined user's own home as writable and not a boundary. The follow-up section has a "Breadth of #342's criteria" paragraph saying #342's criteria ("anywhere outside the scratch directory") are broader than what was probed and that its text is the engineer's to edit; #342 was not changed.

**F15-F19, F23, F24, fixed by 5525074.** F15: the re-recorded hook result's `note-agy-response-shell-relative-outside` does show the fork/exec failure, so the note cites that key. F16: Limits says the mechanism `touch` was refused every time and agy's own shell write was denied (second user profile a, container) or inconclusive (second user profile b). F17: the note says the scan covers only files owned by the throwaway user. F18: the section is "Follow-up issue (filed as #342)", links #342, says "throwaway" as #342 does; `tests/review-docs.test.sh` expects the new heading. F19: the changelog bullet says what the test checks. F23: the second user's own `sudo` is listed as untested. F24: a Provenance table gives each result's recording commit and agy version; the user, cli and container results were not re-recorded.

**F20-F22, F25, fixed by 7fe67f4.** F20: the leak checks reject `/home/`, `/Users/` and `/var/folders/`, and token-bounded runs of 40 or more characters including `-` and `_` (narrowed from a bare run, which tripped on probe key names). F21: `candidate_hook` sets `detect_errors=1`; the hook result is re-recorded. F22: the second-user candidate skips the invoking user's agy-state cleanup. F25: `dk_run` prefixes `docker run` with `timeout 240` or `gtimeout 240` when either exists.

**Re-recorded hook result.** Probe cells and the counts Limits pins are unchanged, no inconclusive cell. It ran with agy 1.5.28 (the others 1.5.27; agy updated itself during the run), and `changed-outside-scratch` lists `<home>/.local/bin/agy`, most likely agy's own self-update; the note says both. The self-tamper denials are 2 and the hook decisions are `read_file:deny=3`, `run_command:deny=5`, `write_file:deny=7`; the note matches.

**Not verified.** That the script changes after the user, cli and container recordings leave their probes unchanged rests on reading the script diff and commit subjects, not on re-running those candidates (the container needs the engineer's Mac).

**Documentation pages changed.** The findings note, `docs/review-engine.md` (Limits), `changelog.d/325.md`.

**Build.** `true` exits 0. `shellcheck -S warning` on the canary and the two test files is clean; `bash tests/run.sh review-docs`, `agy-fixtures` and `changelog` pass. No `agycanary` user remains.

## Log

- 2026-12-09 — Tasks 1-5 (step 1) built and reviewed, branch pushed, waiting for the engineer's Mac run · cost: codeo 1.1.0 · 136m · sonnet-5-5 1.5M in + 37.4M cached / 306k out
- 2026-12-10 — Tasks 6-8 built and reviewed; round 1 handed off to /codeo:qc · cost: codeo 1.1.0 · 240m · sonnet-5-5 1.9M in + 45.3M cached / 365k out
- 2026-12-10 — Task 9 confirmed: follow-up #342 filed and linked from #325 and #326 (checked with gh) · cost: codeo 1.1.0 · 240m · sonnet-5-5 1.9M in + 45.3M cached / 365k out
- 2026-12-10 — round 2 built and reviewed (send-back from qc.md round 1: F1-F12 fixed, F13 pre-existing); handed off to /codeo:qc · cost: codeo 1.1.0 · 28m · sonnet-5-5 240k in + 5.3M cached / 35k out
- 2026-12-10 — round 3 built and reviewed (send-back from qc.md round 2: F14 blocking and F15-F25 fixed; #342 text left to the engineer); handed off to /codeo:qc · cost: codeo 1.1.0 · 10m · sonnet-5-5 250k in + 3.2M cached / 24k out
