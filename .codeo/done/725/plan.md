# Issue #725 — plan

| | |
|---|---|
| Issue | [#725](https://github.com/kbajpai/codeo/issues/725) |
| Branch | `fix/725-release-dry-run-hangs-doctor` |
| Updated | 2026-12-29 |

## Where this stands

Plan written, footprint verified with zero overlaps, and ready for `/codeo:implement`.

## Questions

None.

## Outcome

- **Plan file:** `docs/plans/2026-12-29-725-doctor-timeout-ssh-and-test-timeout.md`
- **Shape:** Scoped executable implementation plan under `docs/plans/`.
- **Key decisions:**
  1. Prevent `SIGTTIN`/`SIGTTOU` stops of uutils `timeout` and bounded probes by running `trap '' TTIN TTOU`, `setsid --wait` (when available), and `-k 5` in `lib/env.sh` (`codeo_run_bounded`) and `scripts/doctor.sh` (`fetch_start`, `lsremote`), plus `GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"` when no custom `GIT_SSH`/`GIT_SSH_COMMAND` is set.
  2. Report `plugin-allow` as `unverified` when `lsremote` times out (`124`/`137`) or fails on a remote URL while preserving `fail` for missing `origin` or unreadable local bare paths.
  3. Block real SSH across tests via `GIT_SSH_COMMAND=false` and `GIT_TERMINAL_PROMPT=0` in `tests/git-env.sh` and `tests/run.sh`, verified against loud-failing `ssh` in `tests/init.test.sh`.
  4. Add portable per-file timeout (`CODEO_TEST_TIMEOUT`, default `600`s) to `tests/run.sh` with tree/session cleanup and timeout reporting.
- **Documentation updated:** `CONTRIBUTING.md`, `docs/skills.md`.

### Footprint

```
files: lib/env.sh, scripts/doctor.sh, tests/git-env.sh, tests/run.sh, tests/doctor-3.test.sh, tests/init.test.sh, tests/run.test.sh, tests/env-allow.tsv, CONTRIBUTING.md, docs/skills.md, changelog.d/725.md, docs/plans/2026-12-29-725-doctor-timeout-ssh-and-test-timeout.md
wiki: none
exclusive: none
sequenced: none
```

## Log

- 2026-12-29 — planned: docs/plans/2026-12-29-725-doctor-timeout-ssh-and-test-timeout.md (engineering optional skills unavailable) · cost: unavailable · time: unavailable
