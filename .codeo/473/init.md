# Issue #473 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/473 |
| Branch | `fix/473-fix-real-hardware-defects-codeo` |
| Owner | kbajpai |
| Updated | 2026-12-18 |

## Where this stands

Branch `fix/473-fix-real-hardware-defects-codeo` cut off `main` at `289d3e41192ae99e9655d57054401399a56269e4`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-18 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/473 — Fix real-hardware defects in `codeo gate` (and test/review env isolation) found on the first live Linux + Mac Studio dry-run |
| State | open · labels `bug`, `priority: high`, `agy` |
| Branch | `fix/473-fix-real-hardware-defects-codeo` off `main` at `289d3e4` |
| Board | Ready → In progress |

**Problem.** The first live `codeo gate` dry-run (Linux host outside UTC, Mac worker `studio.lan`, PR #472) failed 8 of 140 test files in `tests/run.sh` through four defects CI cannot show (UTC, foreground, clean env): (1) `gate_when()` (`scripts/gate.sh:1115-1118`) prints local time with a `Z` suffix; (2) `gate_exec()` (`scripts/gate.sh:459`) runs tests as a background job, so `SIGINT`/`SIGQUIT` start ignored and four exit-130 suites fail (reproduced in the dossier); (3) host `CODEO_GATE_MAC_HOST`, `CODEO_SBX` (via `cm_run()`) and `ANTIGRAVITY_CSRF_TOKEN` (past `agy_env_strip` in `scripts/review.sh`) leak into `tests/run.sh` and headless `agy` reviews; (4) a host `shellcheck` older than the `tools/shellcheck.sh` pin (0.11.0) fails the PR instead of reporting an infrastructure problem. Defects 2-4 were confirmed in the code on `main` at intake; defect 1 is located but not yet reproduced.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `codeo gate status` prints UTC (`...Z`) timestamps regardless of the host's local timezone (`TZ=America/New_York` produces `1970-01-01T00:00:01Z` for epoch `1`).
- [ ] Tests launched by `codeo gate` receive default `SIGINT` handling so `intake-lease.test.sh`, `gnu-free-intake-lease.test.sh`, `codeo-command-update-2.test.sh`, and `codeo-command-rm.test.sh` pass under `codeo gate`.
- [ ] `codeo gate` isolates the `tests/run.sh` environment from host `CODEO_*` overrides (`CODEO_GATE_MAC_HOST`, `CODEO_SBX`, etc.), and `tests/doctor.test.sh` / `tests/fixtures/codeo-command-lib.sh` do not fail when those variables are set on the host.
- [ ] `scripts/review.sh` strips `ANTIGRAVITY_*` / `*TOKEN*` variables so `review-pr.test.sh` passes and headless `agy` reviews never inherit host session tokens.
- [ ] Mismatched host `shellcheck` vs `tools/shellcheck.sh --pin` is surfaced clearly (in `gate.sh` and/or `doctor.sh`) rather than blamed on the PR.
- [ ] `CODEO_GATE_MAC_HOST=<mac-host> bash scripts/gate.sh run <PR#> --dry-run` exits `0` end-to-end on real Linux + Mac hardware (with `TZ=America/New_York` and `CODEO_SBX=true` set), and `bash tests/run.sh` and `tools/shellcheck.sh` pass.

**Out of scope.** Changing the GitHub Actions runner or CI environment; installing or upgrading `shellcheck` on the host from the gate (it reports a mismatch, it does not fix it).

**Open at intake.** (1) Defect 1 is not reproduced: on a UTC host `local TZ=UTC` printed the right time in every case tried, so the reported cause needs a non-UTC `/etc/localtime` with no `TZ` in the environment. (2) Does a headless `agy` need any `ANTIGRAVITY_*` variable to authenticate? Answer before stripping `ANTIGRAVITY_*` or every `*TOKEN*`. (3) Should the gate isolate the test environment, should the tests be hermetic themselves, or both? The criteria name both. Related: #457 (PR #466), PR #472 / #403.

## Log

- 2026-12-18 — initialized: branch fix/473-fix-real-hardware-defects-codeo off main at 289d3e41192ae99e9655d57054401399a56269e4 · cost: codeo 1.3.0 · 1m · sonnet-5-5 21k in + 497k cached / 3k out · time: model 0m18s · tools 0m00s · network 0m20s · engineer 0m00s · idle 0m00s · wall 0m38s · on linux-x86_64
