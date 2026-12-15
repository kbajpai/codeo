# Issue #417 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 graded `495a27b`. Two blocking findings (F1, F2); routed back to `/codeo:implement`. Nothing is open for the engineer.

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

## Log

- 2026-12-15 — qc round 1: back to implement (2 blocking, 8 non-blocking) · cost: codeo 1.1.1 · 30m · opus-5-5 328k in + 3.9M cached / 27k out · sonnet-5-5 197k in + 889k cached / 3k out · time: model 26m46s · tools 2m56s · network 0m00s · engineer 0m00s · idle 0m00s · wall 29m42s · on linux-x86_64
