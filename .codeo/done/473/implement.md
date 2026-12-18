# Issue #473 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/473 |
| Branch | `fix/473-fix-real-hardware-defects-codeo` |
| Updated | 2026-12-18 |

## Where this stands

Tasks 1-9 of `docs/plans/2026-12-18-gate-real-hardware-defects-473.md` are built, reviewed and pushed; the build command (`true`, suite `shell`) exits 0. Task 10, the dry-run on the engineer's own Linux + Mac hardware, is not run by this session and is the engineer's remaining step (below). Nothing is open.

## Questions

None.

## Notes

- 2026-12-18 — the #433 overlap on `tests/review.test.sh` (Task 5 edited it; the plan's footprint lacks it) was found mid-run. #433 merged to `main` as `d5f8b14` (#480) before a question was raised, `overlap.sh` then printed nothing and `inflight.sh` reported no other workflow, so no question was needed. `main` was merged in clean (`6c0f4a7`); `review-pr`, `review-docs` and `tools/shellcheck.sh` pass on the merged tree.

## Outcome

### Built

- **Defect 1, UTC.** `gate_when` in `scripts/gate.sh` uses `local -x TZ=UTC`, so the formatter sees `TZ=UTC` even when the host's `TZ` is unset (the cause on the gatekeeper host: `TZ` unset over `/etc/localtime` → America/New_York). Tests: `t_gate_when_exports_utc_to_the_formatter` (fails before the fix on any host) and `t_status_prints_the_criterions_timestamp_under_a_new_york_zone`.
- **Defect 2, signals.** `gate_exec` runs `trap - INT QUIT` in its subshell before `exec setsid --wait`. Test `t_gate_exec_gives_the_tests_default_sigint` (red: want 130, got 0). The Mac pipeline (`mac_start`) is unchanged.
- **Defect 3, environment.** `gate_codeo_strip` makes the `tests)` gate run `env -u … bash tests/run.sh` for every exported `CODEO_*` except `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES`; `tests/run.sh` drops the same names itself. `tests/fixtures/codeo-command-lib.sh` unsets the `CODEO_*` names `cm_run` forwards, and `tests/fixtures/doctor-lib.sh` unsets `CODEO_GATE_MAC_HOST`. `agy_env_strip` in `scripts/review.sh` also strips `ANTIGRAVITY_*` and any name containing uppercase `TOKEN`.
- **Defect 4, shellcheck pin.** `gate_shellcheck_mismatch` in `scripts/gate.sh` makes any difference from `tools/shellcheck.sh --pin` an infrastructure stop (exit 4, label kept, no PR comment); the probe runs like every gate child (`9>&-`, `</dev/null`, 10 s bound, CR stripped) and a missing, empty, failing or non-version pin means "not checked". `scripts/doctor.sh` fails the `gate` row with the same wording under `gate.mode` local.
- **Tests added or changed:** `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`, `tests/run.test.sh`, `tests/doctor-3.test.sh`, `tests/review-pr.test.sh`, `tests/review-docs.test.sh`, and `tests/review.test.sh` (out of footprint, below).

### Documentation changed

`docs/gate.md` (shellcheck requirement, exit-4 row, "What runs from where", "First run"), `docs/troubleshooting.md` (the `gate.` paragraph), `docs/review-engine.md` (Limits bullet), and `changelog.d/473.md`.

### Build

Suite `shell`, build `true`: exit 0. Not graded here; the suites and acceptance criteria are `/codeo:qc`'s. For information: `tools/shellcheck.sh` exits 0, and `bash tests/run.sh` failed only `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want 15, got 127), which fails identically on a clean `origin/main`.

### Review

Every task had a sonnet task review (Tasks 4 and 6 needed one fix round each). The final whole-branch review found no Critical issue; its one Important finding (docs claimed default `SIGINT` even for a gatekeeper started with `SIGINT` ignored) and a Minor (a pin that is not a version) were fixed in `0f2b0ec` and `6a5bf62`, and a scoped re-review found no new Important issue.

### Deviations from the plan

- **`tests/review.test.sh` edited, not in the plan's footprint.** `assert_agy_env` no longer expects `GH_TOKEN_EXTRA` to reach agy (it is now stripped by `*TOKEN*`). A necessary consequence of the criterion; no overlap remains (Notes).
- **`origin/main` merged twice mid-run** (`ab6f81b` at start; `732fe31` for #421's doctor split; `6c0f4a7` for #433 and #452). On #421's split, the `unset CODEO_GATE_MAC_HOST` moved to `tests/fixtures/doctor-lib.sh` and the doctor cases live in `tests/doctor-3.test.sh`. Also changed on `main` by the last merge: `docs/review-engine.md`, `docs/troubleshooting.md`, `scripts/review.sh`, `tests/review-docs.test.sh`, `tests/review.test.sh` — re-checked, no conflict.
- **Defect 1 cannot be reproduced in this UTC container;** it is proved by the printf-shadow test and by Task 10 on the gatekeeper host.

### Known limits and deferred minors

- A gatekeeper that was itself started with `SIGINT` ignored (a background job of a non-interactive script) cannot reset it; docs say so.
- Deferred: no set-but-unexported `TZ` case; `CODEO_TEST_TIMES` survival and `GH_TOKEN_EXTRA` absence not asserted; `STUB_OSUSER`/`CM_CDPATH` not unset in the fixture; no test of the 10 s probe timeout; the first doctor case can leak a stub `tools/` if `gate_run` fails; no doctor test for a pin newer than the installed or an empty one.
- The shape check covers the pin only; an unreadable installed version shows as "unknown".

### Remaining step for the engineer — Task 10 (their own host)

From a checkout of this pushed branch, `TZ` unset, `shellcheck` 0.11.0 installed, `studio.lan` reachable:

1. `CODEO_GATE_MAC_HOST=studio.lan CODEO_SBX=true ANTIGRAVITY_CSRF_TOKEN=dummy bash scripts/gate.sh run <PR#> --dry-run` → must exit 0. This first run, with `TZ` unset, is the defect-1 proof.
2. `TZ=America/New_York CODEO_GATE_MAC_HOST=studio.lan CODEO_SBX=true bash scripts/gate.sh run <PR#> --dry-run` → must exit 0.
3. `bash scripts/gate.sh status` → timestamps read `…Z` in UTC.

Record the results, with the host's `bash --version` and `/etc/localtime`, on the pull request.

## Log

- 2026-12-18 — implemented Tasks 1-9 of docs/plans/2026-12-18-gate-real-hardware-defects-473.md; Task 10 left to the engineer · cost: codeo 1.3.0 · 187m · sonnet-5-5 1.2M in + 30.3M cached / 147k out · time: model 96m31s · tools 4m38s · network 1m35s · engineer 84m20s · idle 0m00s · wall 187m04s · on linux-x86_64
