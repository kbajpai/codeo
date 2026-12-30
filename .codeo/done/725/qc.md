# Issue #725 — qc

| | |
|---|---|
| Issue | #725 |
| Branch | fix/725-release-dry-run-hangs-doctor |
| Plan | docs/plans/2026-12-29-725-doctor-timeout-ssh-and-test-timeout.md |

## Where this stands

Round 1 cleared with no blocking findings. Ready for `/codeo:close`.

## Questions

_None._

## Notes

_None._

## Outcome

### Round 1 — 2026-12-29

Graded base: abf0ea5e24034f6a42d977a2182cb4bc46165fba

#### Scope (`scripts/scope.sh origin/main HEAD`)

```text
suite.containers=true
suite.shellcheck=true
suite.tests=true
suite.mac=true
```

#### Build and Suites

- `bash scripts/containers.sh --check`: exited `0` (all 21 managed container files `ok`).
- `bash tools/shellcheck.sh`: exited `0` (no warnings).
- `bash tests/run.sh '^doctor-cases' '^doctor-2' '^doctor-3' '^env-docs'`: exited `0`, `all cases passed` (2m53s).
- `bash tests/run.sh '^run.test' '^init.test' '^env-docs' '^links' '^pipefail-safe' '^system-path' '^gnu-free.test' '^env.test'`: exited `0`, `all cases passed` (30s).
- Full `tests` (container Linux) and `mac` suites will run under local `codeo gate` on the PR.

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| With an SSH command that reads from the terminal, `doctor.sh` finishes within its limit and reports the lookup as not verified. | met | `scripts/doctor.sh` (`fetch_start`, `lsremote`, `plugin-allow`), `lib/env.sh` (`codeo_run_bounded`), and `doctor_plugin_allow_unverified_when_ssh_prompts_or_hangs` in `tests/doctor-3.test.sh` (PTY hang, PTY immediate `/dev/tty` failure, and no-`timeout` fallback — all passed). |
| `tests/init.test.sh` passes with real SSH made to fail loudly. | met | `tests/git-env.sh` and `tests/run.sh` export `GIT_SSH_COMMAND=false` and `GIT_TERMINAL_PROMPT=0`; `tests/init.test.sh` prepends a loud-failing `ssh` stub on `PATH` and asserts `$SSH_CALLED_LOG` is empty (`all cases passed`). |
| `tests/run.sh` ends a test file that exceeds a time limit, names it and exits non-zero. | met | `tests/run.sh` (`CODEO_TEST_TIMEOUT`, `_run_with_timeout`, `_kill_tree`, `run_one`) and timeout/child-cleanup/fallback cases in `tests/run.test.sh` (`all cases passed`). |

#### Footprint & Documentation Check

- `bash scripts/overlap.sh --outside 725`: exited `0`, empty output (zero files changed outside the approved footprint).
- Documentation updated in `CONTRIBUTING.md` (`## Tests`), `docs/skills.md` (`plugin-allow` `⚠️` detail), and `changelog.d/725.md`; `tests/links.test.sh` and `tests/env-docs.test.sh` pass.

#### Independent Code Review (QC Code Reviewer #725, `331333c2`)

- **F1 (non-blocking, `/codeo:implement`)** — `setsid --wait` in `tests/run.sh`, `lib/env.sh`, and `scripts/doctor.sh` does not forward `SIGINT`/`SIGTERM` to its detached session on manual Ctrl-C cancellation (intentional trade-off to guarantee `/dev/tty` detachment against uutils `timeout` `SIGTTIN` stops).
- **F2 (non-blocking, `/codeo:implement`)** — `scripts/doctor.sh:406-409` sets `GIT_SSH_COMMAND` when `GIT_SSH` and `GIT_SSH_COMMAND` are unset without checking `git config core.sshCommand`.
- **F3 (non-blocking, `/codeo:implement`)** — `tests/run.sh:256` treats any standalone exit status `124` as a runner timeout without checking `secs >= tmo`.
- **F4 (non-blocking, `/codeo:implement`)** — Minor doc wording notes in `CONTRIBUTING.md:33` (blocks SSH invoked through `git`), `changelog.d/725.md:3` (`setsid --wait` applies to `lsremote` and `codeo_run_bounded`), and optional mention in `docs/troubleshooting.md:390`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — Round 1 QC passed (0 blocking, 4 non-blocking findings) · cost: codeo 1.13.2 · 5m · gemini-4-neon-high 80k in + 2M cached / 5k out · gemini-helium-tiered-xhigh 147k in + 1.5M cached / 42k out · time: model 0m38s · tools 0m36s · network 0m09s · engineer 0m00s · idle 3m07s · wall 4m30s · on unrecorded
