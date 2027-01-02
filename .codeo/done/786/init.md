# Issue #786 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/786 |
| Branch | `fix/786-fix-tests-tests-fail-because` |
| Owner | kbajpai |
| Updated | 2027-01-02 |

## Where this stands

Initialized branch `fix/786-fix-tests-tests-fail-because` off `origin/main` at `5b5d2b819ee8413cbdfe953999395581780851eb`, claimed `#786`, and handed off to `/codeo:plan`.

## Questions

None.

## Notes

- 2027-01-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/786 — fix(tests): tests fail because of the host, the caller's environment or load |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/786-fix-tests-tests-fail-because` off `main` at `5b5d2b819ee8413cbdfe953999395581780851eb` |
| Board | Ready → In progress |

**Problem.** Several tests fail due to the host they run on, caller environment variables, or machine load rather than regressions: `tests/pool-scheduling.test.sh` fails when `agy` is on `PATH` without `claude`; `tests/gate.test.sh` and `tests/run.test.sh` fail with `CODEO_TEST_TIMES=1`; three cases (`codeo-command-update-3.test.sh`, `codeo-command-go-done-serve.test.sh`, and `agy-spike-fixtures.test.sh` F29) fail intermittently under timing or parallel load; and `doctor-3`, `review`, `serve-portable`, and `serve` hit 600 s per-file timeouts on a 20-worker loaded WSL host. Tests must not depend on installed engine CLIs or caller `CODEO_*` variables, intermittent causes must be found and fixed (not retried or skipped), and test code must stay Bash 3.2 and BSD safe.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `pool-scheduling.test.sh` passes with only `agy`, only `claude`, both or neither on `PATH`.
- [ ] `gate.test.sh` and `run.test.sh` pass with `CODEO_TEST_TIMES=1` set by the caller.
- [ ] The cause of each intermittent case is recorded and fixed, and each passes repeated runs under parallel load.
- [ ] The 600 s timeouts are either reproduced and fixed, or recorded as a host limit with the evidence.

**Out of scope.** Making the suite faster in general.

**Open at intake.** The causes of the three intermittent cases and of the WSL timeouts are not known.

## Log

- 2027-01-02 — initialized: branch fix/786-fix-tests-tests-fail-because off main at 5b5d2b819ee8413cbdfe953999395581780851eb · cost: codeo 1.14.1 · 2m · gemini-4-neon-high 96k in + 504k cached / 12k out · time: model 0m18s · tools 0m53s · network 0m41s · engineer 0m00s · idle 0m00s · wall 1m52s · on linux-x86_64
