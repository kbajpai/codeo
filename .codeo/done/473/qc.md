# Issue #473 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/473 |
| Branch | `fix/473-fix-real-hardware-defects-codeo` |
| Updated | 2026-12-18 |

## Where this stands

Round 1 is written: clear. No blocking finding. Criteria 1-5 are met; criterion 6 (the live dry-run on real Linux + Mac hardware) is not checkable here and is the engineer's Task 10. Nothing is open.

## Questions

None.

## Notes

- 2026-12-18 — agy was not asked for; the review is Claude's alone (`models.reviewer` unset → opus).

## Outcome

### Round 1 — 2026-12-18

sync-main: the branch already contains origin/main
Graded base: d5f8b14d5be08873386e6a8ac72e211d5d315d11

**Scope.** `overlap.sh 473` printed nothing (exit 0). `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/473/*.md`, `changelog.d/473.md`); no `deploy=` line (no environment configured). Diff: 22 files, +853/−21.

**Build.** Suite `shell`, build `true`: exit 0.

**Suite.** `bash tests/run.sh`: exit 1, one failing file, `review.test.sh`:

```
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
```

Every other test file passed, including `gate.test.sh`, `doctor{,-2,-3}.test.sh`, `review-pr.test.sh`, `review-docs.test.sh`, `run.test.sh` and `intake-lease.test.sh`. The same single case fails identically on a clean `origin/main` worktree (run during implement, and again on this merged tree), and it does not touch `agy_env_strip`: pre-existing, outside this diff (qc-02). `bash tools/shellcheck.sh`: exit 0.

#### Criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `gate status` prints UTC `…Z` whatever the host zone | `t_gate_when_exports_utc_to_the_formatter` (fails before the fix on any host), `t_status_prints_the_criterions_timestamp_under_a_new_york_zone`; `scripts/gate.sh` `gate_when` `local -x TZ=UTC` | met — the unset-`TZ` host cause is covered by the shadowed-`printf` test; the real-host proof is Task 10 |
| 2 | Tests launched by the gate get default SIGINT; the four exit-130 suites pass | `t_gate_exec_gives_the_tests_default_sigint` (red before: want 130, got 0); `gate_exec` `trap - INT QUIT`; the four suites pass in this run | met — under `gate_exec`'s own background job; a gatekeeper started with SIGINT ignored cannot undo it, and the docs say so |
| 3 | Gate isolates `tests/run.sh` from host `CODEO_*`; `doctor.test.sh` and `codeo-command-lib.sh` do not fail when set | `t_tests_gate_runs_without_host_codeo_variables`, `run.test.sh` delta case, `gate_codeo_strip`; fixture unsets in `codeo-command-lib.sh` and `doctor-lib.sh` | met |
| 4 | `review.sh` strips `ANTIGRAVITY_*` / `*TOKEN*` | `scripts/review.sh:135` (`ANTIGRAVITY_* \| *TOKEN*`), `review-pr.test.sh` `no-antigravity` assertion, `review.test.sh` `assert_agy_env`; `review-pr.test.sh`: all cases passed | met |
| 5 | A shellcheck that differs from the pin is surfaced, not blamed on the PR | `gate_shellcheck_mismatch` (exit 4, label kept, no comment) with older, newer, matching, no-pin, failing-probe and not-a-version tests in `gate.test.sh`; `doctor-3.test.sh` `doctor_gate_fails_on_a_shellcheck_that_differs_from_the_pin` and siblings | met |
| 6 | The dry-run exits 0 on real Linux + Mac hardware; `tests/run.sh` and `tools/shellcheck.sh` pass | `tools/shellcheck.sh` exit 0 here; `tests/run.sh` exit 1 here on the one pre-existing case above; the dry-run needs the engineer's hardware | not yet checkable — the dry-run is Task 10 (engineer's host); `tests/run.sh` is red here only on the case that is red on `origin/main` |

#### Documentation

`docs/gate.md`, `docs/review-engine.md`, `docs/troubleshooting.md` and `changelog.d/473.md` describe what the code does: present tense, no issue numbers in the pages, `(#473)` on the changelog bullets as its convention has it. The exit-4 row, the shellcheck bullet, the signal/environment/UTC paragraph and "First run" all match the code (the signal paragraph names the Mac-pipeline exception and the SIGINT-ignored-on-entry limit). The `qc/wiki-rules` and `qc/invariants-extra` overlays have no text (exit 3); no invariants file is configured.

#### Review

Independent review on opus (`QC review:`) over `d5f8b14..878206a`, without `.codeo/` and `docs/plans/`. It re-checked the zone and signal behaviour itself and ran targeted tests (all passed). Critical: none. Important: none. Its assessment: ready to merge.

#### Findings

- **F1 — non-blocking, `/codeo:implement`'s.** `changelog.d/473.md:7` says the two test fixtures stop reading host `CODEO_*` variables; `tests/fixtures/doctor-lib.sh` unsets only `CODEO_GATE_MAC_HOST` while `scripts/doctor.sh` also reads `CODEO_POOL_TIMEOUT`, `CODEO_PLUGINS_FILE`, `CODEO_SANDBOX_MARK`, `CODEO_DOCTOR_SERIAL_READS`, `CODEO_CONTAINERENV`, `CODEO_DOCKERENV`. Run directly (not through `tests/run.sh`, which strips them all) those still reach the doctor cases. The criterion holds; narrow the wording or strip `CODEO_*` in `doctor-lib.sh`.
- **F2 — non-blocking, `/codeo:implement`'s.** `scripts/doctor.sh:918-920`: the pin-mismatch `elif` comes before the timeout warning and the Mac ssh probe, so a mismatch hides those results in the `gate` row until it is fixed. Cosmetic.
- **F3 — non-blocking, `/codeo:implement`'s.** `scripts/doctor.sh:100-109`: `doctor` runs the checkout's `tools/shellcheck.sh --pin` in any `gate.mode: local` project; a script that ignores `--pin` may lint for up to the 10 s bound before its output is discarded. Result correct, cost bounded.
- **F4 — non-blocking, `/codeo:plan`'s.** `overlap.sh --outside 473` printed `tests/doctor-3.test.sh`, `tests/fixtures/doctor-lib.sh` and `tests/review.test.sh`: the work needs them (#421's test split moved the doctor cases; `*TOKEN*` changes what `assert_agy_env` expects) and the footprint left them out. First-round plan, so not blocking by rule; the #433 overlap on `tests/review.test.sh` is gone (#433 merged as `d5f8b14`).
- **F5 — non-blocking, `/codeo:implement`'s.** `docs/gate.md`'s shellcheck bullet says a missing or empty pin is "not checked" but not that a pin that is not a version is too; the code does so.
- **F6 — non-blocking, pre-existing.** `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want 15, got 127) fails on `origin/main` as well; not this change's.

No issue was filed from this pass. Deferred minors from implement (unasserted `CODEO_TEST_TIMES` survival, no probe-timeout test, and the like) stand as recorded in `implement.md`.

**Remaining for the engineer — Task 10:** on the gatekeeper host (`TZ` unset, shellcheck 0.11.0, `studio.lan` reachable), `CODEO_GATE_MAC_HOST=studio.lan CODEO_SBX=true ANTIGRAVITY_CSRF_TOKEN=dummy bash scripts/gate.sh run <PR#> --dry-run` then the same with `TZ=America/New_York`, each exit 0, and `bash scripts/gate.sh status` printing `…Z`; record the results on the pull request.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-18 — round 1: clear · cost: codeo 1.3.0 · 11m · opus-5-5 247k in + 2.6M cached / 17k out · sonnet-5-5 158k in + 379k cached / 6k out · time: model 10m47s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m52s · on linux-x86_64
