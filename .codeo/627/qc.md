# Issue #627 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/627 |
| Branch | `fix/627-three-tests-fail-when-suite` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. All acceptance criteria, 20x overlapping stress suites, process-matcher audit, `scripts/containers.sh --check`, and `tools/shellcheck.sh` passed. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

- Graded base: `d3ae541f47f47d43abcd70adfcf5de4c2513a3f4`
- Commit graded: `ec2f95b`
- Diff review (`git diff origin/main..HEAD`):
  - `tests/gate.test.sh`: `pid_is_sleep()` uses portable `ps -o stat=,args= -p "$1"`, checks non-zombie and `sleep 61.457`, and scopes strictly to the atomically recorded `$scratch/gc.pid`.
  - `tests/fixtures/gate-lib.sh` & `tests/gate-mac.test.sh`: `stubs/ssh` records launched remote shell PIDs in `$stubs/ssh-remote.pids`; `is_alive()` uses portable `ps -o stat= -p "$1"`; `t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac` replaces `pgrep -f 'codeo-gate\.XXXXXX'` with PID-scoped `wait_gone` checks against `$stubs/ssh-remote.pids` and `$scratch/mac-pid`.
  - `tests/agy-boundary-real.test.sh`: splits `preflight()` (platform, `sudo -n`, `useradd`/`userdel`/`runuser`/`flock`) from `gate()`, serializes concurrent runs on fd 6 via a stable per-user lock file resolved from `/etc/passwd` (`~/.local/state/codeo/codeo-agy-boundary-real-test-<uid>.lock`, fallback `/tmp`), closes fd 6 (`6>&-`) in every case subshell and `cleanup`'s `reap`, and raises sleeper-start poll ceilings from 10 s to 60 s. `lib/agy-boundary.sh` is untouched (respecting out-of-scope `#617`).
  - `templates/containers/.devcontainer/codeo-container.sh`, `.devcontainer/codeo-container.sh`, `templates/containers.manifest`, & `tests/cmd-mode.test.sh`: replaces `printf ... | docker ...` with Bash 3.2-portable here-strings (`<<<`) in `add_metadata` and `ensure_record` (stamped revision 81), eliminating `SIGPIPE` (`rc=141`) under `set -euo pipefail`, and drains stdin in `tests/cmd-mode.test.sh`'s `docker` stub on `build ... -`.
  - `changelog.d/627.md`: present and accurate.
- Suites verified:
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/shellcheck.sh` — pass
  - `bash tests/run.sh ^cmd-mode ^containers ^host-launch ^agy-boundary ^dossier-check ^qc-verdict` — pass (`all cases passed`)
  - `t_term_kills_the_gates_grandchildren` — 20/20 consecutive runs passed beside a concurrent `sleep 61.457`
  - `tests/gate.test.sh` — 20/20 overlapping full runs (5 concurrent workers × 4 consecutive runs) passed
  - `tests/gate-mac.test.sh` — 20/20 consecutive runs passed with a concurrent overlapping `gate-mac.test.sh` looping beside it
  - `tests/cmd-mode.test.sh` — 20/20 consecutive runs passed under `taskset -c 0-3` with a concurrent overlapping `cmd-mode.test.sh` looping beside it (plus 2,400/2,400 direct 1-CPU 8-worker here-string stress runs)
  - `tests/agy-boundary-real.test.sh` — 20/20 consecutive host runs passed with concurrent overlap (host lacks passwordless `sudo -n`), plus 20/20 overlapping shimmed `flock` serialization pairs passed with 0 cross-reaps
  - Process-matcher audit (`grep -rnE 'pgrep|pkill|pidof|killall' tests/`) — 0 un-scoped matchers remaining
- Acceptance criteria:

| # | Criterion | Evidence | Verdict |
|---|---|---|---|
| 1 | Each test passes 20 consecutive runs with a second full suite run looping beside it | `t_term_kills_the_gates_grandchildren` 20/20 beside `sleep 61.457`; `tests/gate.test.sh` 20/20 overlapping full runs (5×4); `tests/gate-mac.test.sh` 20/20 overlapping; `tests/cmd-mode.test.sh` 20/20 overlapping under `taskset -c 0-3` (+ 2,400/2,400 here-string stress runs); `tests/agy-boundary-real.test.sh` 20/20 overlapping host runs + 20/20 overlapping shimmed `flock` pairs with 0 cross-reaps | met |
| 2 | No test matches a process belonging to another run | `grep -rnE 'pgrep\|pkill\|pidof\|killall' tests/` shows 0 un-scoped matchers; `tests/gate.test.sh` and `tests/gate-mac.test.sh` scope strictly to recorded PIDs via `ps -o stat=... -p "$pid"` | met |

- Additional checks:
  - [x] Causes that were only suspected are confirmed and reproduced before being fixed (documented in `plan.md` and `implement.md`).
  - [x] Bash 3.2 + BSD/macOS portable; passes `bash tools/shellcheck.sh` and `bash scripts/containers.sh --check`.
- Documentation pages changed under `docs/`: none (plan added under `docs/plans/`).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: clear (`containers`, `shellcheck`, targeted suites, 20x overlapping stress suites, process-matcher audit, Bash 3.2 portability); forwarded to `/codeo:close` · cost: unavailable · time: unavailable
