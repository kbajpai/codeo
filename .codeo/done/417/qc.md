# Issue #417 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Updated | 2026-12-15 |

## Where this stands

Round 3 graded `1b53980`. No blocking finding: the whole suite passes (one carried load flake that passes alone) and the CI-failing case passes under CI-like conditions. Verdict clear; forward to `/codeo:close`. Nothing is open for the engineer.

## Questions

None.

## Notes

- 2026-12-15 — `sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`; no `also changed on` lines. `overlap.sh 417` printed nothing (the two #405 overlaps were answered in `implement.md`). `overlap.sh --outside 417` printed nothing: every changed path is inside the plan's footprint.
- 2026-12-15 — no shared environment is configured, so there is no environment block and no lease to release or check. Lease `skill:doctor` stays with #417.
- 2026-12-15 — no invariants file and no overlay rules (`overlay.sh qc invariants-extra`, `qc wiki-rules` exit 3); the reviewer worked from the criteria and the diff. No agy cue.
- 2026-12-15 — `tests/wiki-fingerprint.test.sh` failed a speed check in the full run (also seen once at implement), and passes alone (`all cases passed`, 2m24s). The branch changes nothing it reads (`F10`).

## Outcome

### Round 1 — 2026-12-15

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

**Scope** (`scope.sh origin/main HEAD`):

```
scope: suite shell needed for unclassified paths:
  .codeo/417/implement.md
  .codeo/417/init.md
  .codeo/417/plan.md
  changelog.d/417.md
suite.shell=true
```

12 files, 1195 insertions, 148 deletions (`git diff origin/main...HEAD --stat`).

**Build** — suite `shell`, `build: true`: exit 0.

**Suites** — `bash tests/run.sh`, exit 1:

```
=== FAIL: env-docs.test.sh
FAIL case_every_variable_read_is_documented_or_allowlisted: CODEO_DOCTOR_SERIAL_READS is read by the code but not documented; document it, or add it to tests/env-allow.tsv with a reason
=== FAIL: wiki-fingerprint.test.sh
FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]
1 case(s) failed
failed: env-docs.test.sh wiki-fingerprint.test.sh
exit=1
```

Re-run alone: `bash tests/env-docs.test.sh` fails with the same line (a real failure); `bash tests/wiki-fingerprint.test.sh` prints `all cases passed` (a load flake). Every other file, including `doctor.test.sh`, `readme.test.sh`, `closing-block.test.sh`, `close-skill.test.sh`, `pipefail-safe.test.sh` and `skills-doc.test.sh`, passed in that run. `shellcheck -S warning scripts/doctor.sh`: no output, exit 0. `bash scripts/doctor.sh --help` and `-h`: 8 lines on stdout, nothing on stderr, exit 0.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `superpowers` verified under `CLAUDE_CONFIG_DIR` | `doctor_superpowers_reads_claude_config_dir`, `doctor_superpowers_unreadable_file_under_claude_config_dir_cannot_verify` (passed in the full run) | met |
| 2 | `shellcheck -S warning scripts/doctor.sh` clean | the command above: no output, exit 0 | met |
| 3 | malformed `review.agy.*` fails with `review.sh settings`'s diagnostic | `doctor_agy_invalid_settings_fail_naming_the_diagnostic` (passed in the full run); `scripts/doctor.sh` agy block | met |
| 4 | `--help` and `-h` print help, exit 0 | the two commands above; `doctor_help_prints_usage_and_exits_zero` | met |
| 5 | suite command with `KEY=VAL` prefixes resolves the executable word | `doctor_suites_resolves_the_word_after_env_assignments` (passed) | met |
| 6 | git identity check; host-service/pool check bounded by a timeout | `doctor_git_identity_*` (2), `doctor_host_service_*` (6), all passed; the bound is `codeo_timeout_bin` 40 s | met |
| 7 | independent reads faster with deterministic order; informational rows distinguished, exit 0 | `doctor_network_reads_run_in_parallel`, `doctor_output_is_the_same_with_parallel_reads`, `doctor_markdown_marks_an_unverified_row` (passed); the reviewer timed 12 stubbed `gh` calls at 5 s parallel against 16 s serial. The serial fallback tests are never run (F1). | met |
| 8 | skill names no row counts and is trimmed; docs and tests pass; `bash tests/run.sh` passes | skill and docs: `doctor_skill_is_cheap_and_names_no_row_counts`, `doctor_docs_describe_the_new_rows`, `readme.test.sh` pass. `bash tests/run.sh` exits 1 (F2). | not met — `bash tests/run.sh` fails on `env-docs.test.sh` (F2) |

**Documentation check.** The pages the plan names (`docs/skills.md` `## doctor`, `docs/troubleshooting.md` doctor group) say what the code does for the always-printed (21) and conditional (7) rows, the rows that can show ⚠️ and the `agy` failure rule; no issue number, "now" or "no longer" in the added lines. The exceptions are F4, F5 and F8. `CODEO_DOCTOR_SERIAL_READS` is documented nowhere (F2).

**Review** (independent code review, Opus; findings unlabelled, no cue). It confirmed that the eight criteria are met, and ran five focused tests, all passing.

**Findings**

- F1 — blocking, `/codeo:implement`'s. `tests/doctor.test.sh`: `doctor_serial_reads_give_the_same_output` and `doctor_falls_back_to_tmp_when_tmpdir_is_unusable` are defined but missing from the final `for c in …` list (each name appears once in the file), so the serial read path and the `TMPDIR` fallback, both from `8994d48`, have no coverage in `bash tests/run.sh`. Both pass when run by hand. Add the two names to the list.
- F2 — blocking, `/codeo:implement`'s. `tests/env-docs.test.sh` fails: `CODEO_DOCTOR_SERIAL_READS` is read by `scripts/doctor.sh` and is neither documented nor in `tests/env-allow.tsv`. Criterion 8 needs `bash tests/run.sh` clean. Document it where the other environment variables are documented, or allowlist it with a reason; it is a test and fallback switch.
- F3 — non-blocking, `/codeo:implement`'s. `scripts/doctor.sh:119` and commit `8994d48` say doctor reaches the `deps` row on bash older than 4, but `mapfile` at `scripts/doctor.sh:810` (code from `421fced`, line 591 there) leaves `want_types` unset and `"${want_types[@]}"` is fatal under `set -u` on bash 3.2 when gh can read the rulesets; `${want[-1]}` at `:826` would fail next. Set `want_types=()` and read with a `while read` loop, or narrow the comment to the fetch phase.
- F4 — non-blocking, `/codeo:implement`'s. `scripts/doctor.sh:1125-1131`: in pool mode `home-launch.sh ping` exits 0 when any host answers, including `serve: refused`, so the row is ✅ while `docs/troubleshooting.md` (host-service entry) and `docs/skills.md` say a refusal fails. True only for the single-host `client.conf` path. Mark an all-refused pool answer unverified or fail, or reword the two pages.
- F5 — non-blocking, `/codeo:implement`'s. `scripts/doctor.sh:1132` maps every exit 3 to "no host answered; /codeo:init falls back to the manual start", but `home-launch.sh` also exits 3 for "no host service configured" and "ssh is not installed" (`:126-137`), and the stderr reason is dropped. Append the first line of the error output to the detail.
- F6 — non-blocking, `/codeo:implement`'s. `scripts/doctor.sh:46` prints `usage: doctor.sh [--markdown]`; the header comment documents `[-h|--help]` too.
- F7 — non-blocking, `/codeo:implement`'s. `tests/doctor.test.sh:1035` sets `CODEO_PLUGINS_FILE=…` without exporting it, so the "installed" baseline run reads an absent file; the comparison passes for the wrong reason.
- F8 — non-blocking, `/codeo:implement`'s. The plugin-pin and plugin-allow entries (`docs/troubleshooting.md:320`, `:332`), `docs/configuration.md:32` and the plugin-pin sentence of `docs/skills.md` say `ok … cannot verify` without saying the table shows ⚠️. `docs/configuration.md` is outside the plan's footprint, so a fix there is a plan gap to take up in a new plan round or its own issue; the other pages are in footprint.
- F9 — non-blocking, `/codeo:implement`'s. `skills/doctor/SKILL.md`: "one step per ❌ row … ending with re-running `/codeo:doctor`" conflicts with "Steps are two to five" when more than four rows fail; add a tie-break (group them).
- F10 — non-blocking, not this change's. `tests/wiki-fingerprint.test.sh` `fingerprint_bounds_the_walk_of_ignored_ignore_files` fails its speed check under load and passes alone; the branch does not touch the code it hashes (`scripts/doctor.sh` only changed among scripts) and the reviewer agrees.

Parked from `implement.md` and not re-raised: the bash 3.2 `${x,,}` near the ruleset-tags row (the same family as F3), the missing test assertions, the extra CODEOWNERS/ruleset fetches. No issue was filed in this pass.

**Routing.** F1 and F2 are blocking and are the implementer's; F3-F9 ride along in the same round and are the implementer's too. The plan was not wrong, so nothing goes to `/codeo:plan`. No release: no lease on a shared environment is configured.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-15

Graded base: 421fced6884f05610757a413ff5620ee15bf8a5c

Round 2 re-ran the whole pass on `3855d78` after the send-back (`implement.md` round 2, commits `5a40cb1`..`feedb87` and the round 2 dossier). `sync-main.sh --abort-on-conflict`: the branch already contains `origin/main`. `overlap.sh 417`: nothing printed. `overlap.sh --outside 417` printed `tests/env-allow.tsv`: the file F2 needed outside the plan's footprint; the plan is on its first round, so by rule this is not blocking. `scope.sh origin/main HEAD`: `suite.shell=true` (the same unclassified paths as round 1, plus `.codeo/417/qc.md`). 14 files, 1376 insertions, 150 deletions.

**Build** — suite `shell`, `build: true`: exit 0.

**Suites** — `bash tests/run.sh`, whole:

```
all cases passed
exit=0
```

`shellcheck -S warning scripts/doctor.sh`: no output, exit 0. `bash scripts/doctor.sh --help` prints `usage: doctor.sh [--markdown] [-h|--help]` and exits 0; `-h` exits 0. Every `doctor_*` test function in `tests/doctor.test.sh` is now in its run list (checked by name).

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `superpowers` verified under `CLAUDE_CONFIG_DIR` | `doctor_superpowers_reads_claude_config_dir`; the baseline assertion added in round 2 | met |
| 2 | `shellcheck -S warning scripts/doctor.sh` clean | the command above, no output | met |
| 3 | malformed `review.agy.*` fails with the diagnostic | `doctor_agy_invalid_settings_fail_naming_the_diagnostic` | met |
| 4 | `--help` and `-h` print help, exit 0 | the commands above; `doctor_help_prints_usage_and_exits_zero` | met |
| 5 | suite command with `KEY=VAL` prefixes resolves the executable word | `doctor_suites_resolves_the_word_after_env_assignments` | met |
| 6 | git identity; host-service/pool check under a bounded timeout | `doctor_git_identity_*`, `doctor_host_service_*` including the two added in round 2 (a pool answered only with refusals; the two exit-3 causes) | met |
| 7 | reads faster with deterministic order; ⚠️ for unverified rows, exit 0 | `doctor_network_reads_run_in_parallel`, `doctor_output_is_the_same_with_parallel_reads`, `doctor_serial_reads_give_the_same_output` (now in the run list), `doctor_markdown_marks_an_unverified_row`; the reviewer ran four of these in a scratch copy | met |
| 8 | skill without row counts; docs and tests pass; `bash tests/run.sh` passes | `doctor_skill_is_cheap_and_names_no_row_counts`, `doctor_docs_describe_the_new_rows`, and the full suite exit 0 above | met |

**Documentation check.** The pages in the plan (`docs/skills.md` `## doctor`, the doctor group of `docs/troubleshooting.md`) match the code for the always-printed (21) and conditional (7) rows, the ⚠️ rows (including plugin-pin and plugin-allow, added in round 2) and the host-service outcomes, apart from the wording gaps in G2. No issue number, "now" or "no longer" in the added lines. `CODEO_DOCTOR_SERIAL_READS` is allowlisted as a test seam (`tests/env-allow.tsv`), not documented.

**Review** (independent code review, Opus; unlabelled, no cue). All eight criteria met; four focused tests run in a scratch copy passed; it reproduced G1 with a two-host `pool.conf` and an `ssh` that sleeps.

**Findings**

Recap: F1 (blocking in round 1) — fixed by `5a40cb1`; F2 (blocking in round 1) — fixed by `5a40cb1`; F3-F9 — fixed by `5d28c79` and `feedb87` (the round 2 review approved the range).

- G1 — non-blocking, `/codeo:plan`'s. `scripts/doctor.sh` host-service block (≈lines 1118-1135): `home-launch.sh ping` counts a host whose ssh did not return within `CODEO_POOL_TIMEOUT` as answered (`serve: docker did not answer`, `home-launch.sh:223-227`, exit 0), so a pool where every host hung shows ✅ although `/codeo:init` would fall back to the manual start. The code does what the plan decided (✅ when a host answers); the plan did not say what a hung host is. Worth its own issue; the row stays exit 0 either way.
- G2 — non-blocking, `/codeo:implement`'s. Wording in the new text: `docs/skills.md:377` says an answer "names the hosts" (only a pool does; a single host prints `ok host-service: serve: ok`) and lists three of the five ⚠️ outcomes (it omits "no answer within 40 s" and "not checked: no timeout or gtimeout"); `docs/troubleshooting.md` host-service entry says "every host of a pool answered with a refusal", while the code also fails a pool where one host refuses and the rest are silent; the "Reads and writes" bullet does not name the serve directory or `home-launch.sh ping`.
- G3 — non-blocking, `/codeo:implement`'s. No test for the host-service 124/137 path or that `CODEO_POOL_TIMEOUT=10` reaches `home-launch.sh` (already parked from round 1).
- G4 — non-blocking, `/codeo:implement`'s. `doctor_network_reads_run_in_parallel` rests on integer seconds (`3 * elapsed < 2 * calls`); it passed in the full run, and the margin is a few seconds under load.
- G5 — non-blocking, `/codeo:implement`'s. `scripts/doctor.sh` git-identity row says `user.name is not set` when `git` is missing; the `deps` row names the real cause.
- G6 — non-blocking, `/codeo:implement`'s. One `gh api` per ruleset is started at once, so a repository with many rulesets could meet GitHub's secondary rate limit; no cap.
- G7 — non-blocking, `/codeo:implement`'s. Cleanup signals only the direct child of an unused read, so a grandchild such as `git-remote-https` can outlive the run; it holds no pipe and nothing waits for it.

Carried, not re-raised: `docs/configuration.md:32` says `cannot verify` without the ⚠️ mark (outside the plan's footprint: a later plan round or its own issue); the bash 3.2 constructs (`mapfile`, `${x,,}`) ahead of `deps` (own issue); `tests/wiki-fingerprint.test.sh` is a load flake that failed in round 1 and passed in this round's full run (it is not touched by the branch). No issue was filed in this pass: G1 and the bash 3.2 constructs are suggested for `/codeo:issue`.

**Routing.** No blocking finding: the build passes, the whole suite passes, and all eight criteria are met. The non-blocking findings are recorded here and do not send the change back. No shared environment is configured, so there is no lease to release.

**Verdict: clear — forward to `/codeo:close`.**

### Round 3 — 2026-12-15

Graded base: 639bd57ed47405c96b4659f88289eea7b6d9c9e9

Behind: merged 1 commit from origin/main before grading

Round 3 re-ran the whole pass on `1b53980` after the send-back from `close.md` round 2 (CI failure on #436: `shard 3/6` and the aggregate `tests`, case `init.test.sh` `an_unattended_run_adopts_another_project`, an extra `fail git-identity` row on a runner with no git identity). The fix is `0f2dfdf` (`tests/init.test.sh`, `new_clone` sets `user.name` and `user.email`, +3 lines). `sync-main.sh --abort-on-conflict` found the branch already containing `origin/main` (the one commit, `639bd57` #435, was merged by implement round 3 as `1da5182`). `overlap.sh 417`: nothing printed. `overlap.sh --outside 417`: printed `tests/env-allow.tsv` (the round 1 fix for F2, already recorded; non-blocking on a first-round plan) and `tests/init.test.sh` (the CI fix; a test file the plan's footprint did not name, non-blocking on a first-round plan and the change the send-back asked for). `scope.sh origin/main HEAD`: `suite.shell=true`. Diff stat: 16 files, 1488 insertions, 150 deletions.

**Build** — suite `shell`, `build: true`: exit 0.

**Suites** — `bash tests/run.sh`, whole, under heavy load (load average 19-27 from the parallel review): every case passed except one, `wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, a wall-clock check). It failed the same way in round 1 and passed alone; `git diff` shows this branch touches neither it nor the wiki scripts. Run alone just after: `all cases passed` (2m10s). This is the carried load flake, not a finding on this change.

The failing case from CI, under a CI-like environment (`env -i PATH="$PATH" HOME=/nonexistent GIT_CONFIG_NOSYSTEM=1 bash tests/init.test.sh`): `all cases passed`. On CI at this head, `shard 3/6` and `shellcheck` completed `success`; the remaining shards were still running when checked.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `superpowers` verified under `CLAUDE_CONFIG_DIR` | `doctor_superpowers_reads_claude_config_dir` | met |
| 2 | `shellcheck -S warning scripts/doctor.sh` clean | reviewer's run, no warnings, exit 0 (unchanged since round 2) | met |
| 3 | malformed `review.agy.*` fails with the diagnostic | `doctor_agy_invalid_settings_fail_naming_the_diagnostic` | met |
| 4 | `--help` and `-h` print help, exit 0 | `doctor_help_prints_usage_and_exits_zero` | met |
| 5 | suite command with `KEY=VAL` prefixes resolves the executable word | `doctor_suites_resolves_the_word_after_env_assignments` | met |
| 6 | git identity; host-service/pool check under a bounded timeout | `doctor_git_identity_*`, `doctor_host_service_*` | met |
| 7 | reads faster with deterministic order; ⚠️ for unverified rows, exit 0 | `doctor_network_reads_run_in_parallel`, `doctor_output_is_the_same_with_parallel_reads`, `doctor_serial_reads_give_the_same_output`, `doctor_markdown_marks_an_unverified_row` | met |
| 8 | skill without row counts; docs and tests pass; `bash tests/run.sh` passes | `doctor_skill_is_cheap_and_names_no_row_counts`, `doctor_docs_describe_the_new_rows`, and the full suite above (one load-flake case, passing alone) | met |

**Documentation check.** The diff since round 2 is one test file, so the pages are as round 2 judged them (`docs/skills.md` `## doctor`, the doctor group of `docs/troubleshooting.md`); the reviewer found them matching the code apart from the wording gaps recorded below.

**Review** (independent code review, Opus; unlabelled, no cue). All eight criteria met; it ran `doctor`, `init`, `readme` and `closing-block` tests hermetically in a scratch copy and they passed. No Critical or Important finding.

**Findings**

Recap: F1 (blocking in round 1) — fixed by `5a40cb1`; F2 (blocking in round 1) — fixed by `5a40cb1`; F3-F9 — fixed by `5d28c79` and `feedb87`; the CI failure from `close.md` round 2 — fixed by `0f2dfdf`.

- H1 — non-blocking, `/codeo:implement`'s. `tests/init.test.sh` does not `unset CLAUDE_CONFIG_DIR`, though `tests/doctor.test.sh:127` does. Checked: `tests/init.test.sh` has no reference to it, and this container exports `CLAUDE_CONFIG_DIR=/workspaces/.claude`. Doctor now reads `superpowers` from `$CLAUDE_CONFIG_DIR` first, so in a dev container whose config lacks superpowers the exact-fail-rows assertion would see `fail superpowers` and fail. It passes on CI (variable unset) and here (superpowers installed): latent, the same class as the CI failure.
- H2 — non-blocking, `/codeo:implement`'s. `doctor.sh` fails the `agy` row when `review` or `review.agy` is not an object (`review.sh settings` exit 2), which the docs describe only as "an invalid `review.agy.*` setting"; defensible, wording only.
- H3 — non-blocking, `/codeo:implement`'s. `docs/skills.md` says an absent, signed-out or unanswering agy "stays `ok`"; in `--markdown` an absent or unanswering one is ⚠️ (the troubleshooting entry says so correctly). Same family as G2.
- G1-G7 from round 2 stand, non-blocking, unchanged by this round's diff (the hung-pool ✅; wording; the missing 124/137 test; the integer-second parallel test, which the reviewer also noted; the git-identity message when `git` is missing; unbounded ruleset reads; grandchildren of unused reads). The reviewer's orphaned-children point is G7.

Carried, not re-raised: `docs/configuration.md:32` says `cannot verify` without the ⚠️ mark (outside the plan's footprint); the bash 3.2 constructs (`mapfile`, `${x,,}`) ahead of `deps` (own issue); `tests/wiki-fingerprint.test.sh` timing flake under load (not this branch's).

**Routing.** No blocking finding: the build passes, the whole suite passes apart from the carried load flake that passes alone, the CI-failing case passes under CI-like conditions, and all eight criteria are met. The non-blocking findings are recorded here and do not send the change back. No shared environment is configured, so there is no lease to release.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-15 — qc round 1: back to implement (2 blocking, 8 non-blocking) · cost: codeo 1.1.1 · 30m · opus-5-5 328k in + 3.9M cached / 27k out · sonnet-5-5 197k in + 889k cached / 3k out · time: model 26m46s · tools 2m56s · network 0m00s · engineer 0m00s · idle 0m00s · wall 29m42s · on linux-x86_64
- 2026-12-15 — qc round 2: clear (0 blocking, 7 non-blocking) · cost: codeo 1.1.1 · 9m · opus-5-5 409k in + 4.5M cached / 24k out · sonnet-5-5 34k in + 1.2M cached / 5k out · time: model 9m10s · tools 0m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 9m26s · on linux-x86_64
- 2026-12-15 — qc round 3: clear (0 blocking, 3 new non-blocking) · cost: codeo 1.1.1 · 24m · opus-5-5 386k in + 5.4M cached / 18k out · sonnet-5-5 276k in + 2.7M cached / 6k out · time: model 20m30s · tools 3m31s · network 0m00s · engineer 0m00s · idle 0m00s · wall 24m01s · on linux-x86_64
