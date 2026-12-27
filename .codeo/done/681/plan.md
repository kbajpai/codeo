# Issue #681 — plan

| | |
|---|---|
| Issue | [#681](https://github.com/kbajpai/codeo/issues/681) — fix(gate): tests fail on the remote Linux worker (SIGINT ignored, no origin/main) |
| Branch | `fix/681-fix-gate-tests-fail-remote` |
| Updated | 2026-12-27 |

## Where this stands

Plan complete and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Also observed while investigating: `scripts/gate-mac.sh` has the same `exec 8>&- 2> /dev/null || true` stderr-clobbering pattern (lines 106, 161, 167, 173, 174, 202, 208). Left untouched here to keep #681 scoped to the remote Linux worker; worth filing as a follow-up during `/codeo:triage`.

## Outcome

Plan: `docs/plans/681-fix-gate-remote-linux-worker.md`.

**Decisions.**
- Restore `SIGINT` and `SIGQUIT` to `SIG_DFL` inside `scripts/gate-linux.sh` via `perl` (with `python3` fallback) right before `exec bash -c 'set -m ...'`, plus `trap - INT QUIT` before launching host suite commands, so every suite gets default signal dispositions even when `gate-linux.sh` is launched as a background job of non-interactive `dash`/`sh`.
- Pass `<base-branch>` from `scripts/gate.sh` (`linux_remote_cmd`) as an optional 6th argument to `scripts/gate-linux.sh` (with fallback to `$dir/trusted-config.json`'s `.baseBranch`, else `main`), and populate `refs/remotes/origin/<base>` (verified against `$base_sha`) and `refs/remotes/origin/HEAD` in `unpack_ref` and container suite isolated checkouts so `scripts/overlay.sh` reads committed base-branch overlays.
- Fix all `exec 8>&- 2>/dev/null || true` statements in `scripts/gate-linux.sh` to `exec 8>&- || true` so closing fd 8 never redirects stderr to `/dev/null`, emit newline-prefixed `ok`/`FAIL` markers with per-suite elapsed seconds, and harden `gate_run_linux_remote` in `scripts/gate.sh` to validate parsed suite names against `lnames` and fall back to the first unpassed suite rather than overwriting `lnames[0]`.
- Drain stdin (`cat >/dev/null`) in the `docker` stub of `t_pool_add_auto_registers_projects_and_holder_forwards_codename` in `tests/serve-multiproject.test.sh` to eliminate the SIGPIPE (`rc=141`) flake under parallel load.

**Rejected.** Relying on `trap - INT QUIT` inside `linux_remote_cmd` alone (verified that Ubuntu `dash` ignores `trap - INT QUIT` in background subshells of a non-interactive shell); editing `templates/containers/.devcontainer/codeo-pool.sh` (real `docker run -i` always drains stdin; only the test stub omitted `cat >/dev/null`).

**Documentation.** `changelog.d/681.md` and `docs/plans/681-fix-gate-remote-linux-worker.md`.

### Footprint

```
files:      scripts/gate.sh, scripts/gate-linux.sh, tests/gate-linux.test.sh, tests/serve-multiproject.test.sh, docs/plans/681-fix-gate-remote-linux-worker.md, changelog.d/681.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/681-fix-gate-remote-linux-worker.md · cost: unavailable
