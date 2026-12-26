# Issue #627 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/627 |
| Branch | `fix/627-three-tests-fail-when-suite` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. All three root causes (plus a sibling un-scoped `pgrep -f` in `tests/gate-mac.test.sh`) were traced and reproduced before planning. Plan saved at `docs/plans/2026-12-25-flaky-overlapping-tests-627.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-flaky-overlapping-tests-627.md`.

Confirmed root causes:

- `tests/gate.test.sh` `t_term_kills_the_gates_grandchildren` matches `pgrep -f 'sleep 61.457'` across all processes on the host (reproduced: `FAIL: t_term_kills_the_gates_grandchildren — grandchild gone: want [no] got [yes]`). Scanning all of `tests/` also found `tests/gate-mac.test.sh:304` matching `pgrep -f 'codeo-gate\.XXXXXX'` across all host processes (reproduced: `FAIL: t_a_mac_failure_stops_nothing_early_but_the_suite_failure_cancels_the_mac — no mac-check left: want [] got [<pid>]`).
- `tests/agy-boundary-real.test.sh` runs each invocation with a fresh `XDG_STATE_HOME=$root/state` while creating real `codeo-agy-*` OS users in the shared `/etc/passwd` (`comment="codeo-agy-boundary uid=<me>"`). When two runs overlap, Run B's `boundary_up` -> `boundary_reap` sees Run A's live user without a state file in Run B's `$XDG_STATE_HOME` and deletes it out from under Run A (reproduced with shims: Run B logged `reaped: codeo-agy-91d6d967`, Run A observed `A-USER-DELETED:codeo-agy-91d6d967`), and host-wide `getent passwd` / `reap` assertions collide. (`lib/agy-boundary.sh` concurrent-DB cleanup is #617 and stays untouched.)
- `tests/cmd-mode.test.sh` `build_adds_the_devcontainer_metadata_label` fails under CPU load because `codeo-container.sh:1121` (`add_metadata`) pipes `printf 'FROM ...' | docker build ... -` under `set -euo pipefail`, and the test's stub `docker` exits 0 without reading stdin; when the stub exits before `printf` writes, `printf` takes `SIGPIPE` (`rc=141`), causing `add_metadata` to emit the forbidden `note: no devcontainer.metadata` line (reproduced directly under 1-CPU 8-worker load: 5/8 workers hit `rc=141` within 118 iterations). `ensure_record` (`codeo-container.sh:1967`) uses the same `printf ... | docker exec -i` pattern.

Decisions:

- Replace `pgrep -f` in `tests/gate.test.sh` and `tests/gate-mac.test.sh` with PID-scoped `ps -o stat=... -p "$pid"` checks using PIDs recorded inside each run's `$scratch` / `$stubs`.
- Serialize `tests/agy-boundary-real.test.sh` per invoking OS user with `flock` on fd 6 (closed with `6>&-` in child subshells/reap) acquired after platform/sudo/tool preflight and held across `gate()` through `EXIT` cleanup; raise sleeper-start poll ceiling from 10 s to 60 s.
- Replace `printf ... | docker ...` in `templates/containers/.devcontainer/codeo-container.sh` (`add_metadata` and `ensure_record`) with Bash 3.2-portable here-strings (`<<<`), re-stamp and render via `scripts/containers.sh`, and drain stdin in `tests/cmd-mode.test.sh`'s `docker` stub on `build ... -`.

Documentation pages changed under `docs/`: none.

### Footprint

```
files:      tests/gate.test.sh, tests/gate-mac.test.sh, tests/fixtures/gate-lib.sh, tests/agy-boundary-real.test.sh, templates/containers/.devcontainer/codeo-container.sh, .devcontainer/codeo-container.sh, templates/containers.manifest, tests/cmd-mode.test.sh, changelog.d/627.md, docs/plans/2026-12-25-flaky-overlapping-tests-627.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-flaky-overlapping-tests-627.md (all three root causes + gate-mac sibling confirmed and reproduced; no open questions) · cost: unavailable · time: unavailable
