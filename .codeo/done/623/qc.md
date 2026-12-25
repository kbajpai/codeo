# Issue #623 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/623 |
| Branch | `fix/623-codeo-rm-container-removes-pool` |
| Updated | 2026-12-25 |

## Where this stands

Round 2 QC clear. All suites (`containers`, `shellcheck`, `tests` 164/164 on Linux, `mac` 27/27 on `studio.lan`) and Independent QC Reviewer Round 2 passed. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

- Graded base: `08abfd8396627898cfddc80a59ba39d6b3cc0d70`
- Reviewer: Independent QC Reviewer subagent (`fed32b88-25c5-41dc-949c-d7b34cbe0660`)
- Production code (`templates/containers/.devcontainer/codeo`, `codeo.1`, embedded heredoc, manifest, `changelog.d/623.md`): clean across all edge cases.
- Blocking finding `B1`: `t_pool_end_to_end_rm_container_vs_worktree_on_worker` shared `$bin/docker` between controller and worker (so Case B bypassed `ssh` via `local_has`), and `docker volume ls` exited 1 when `$cstate` was absent (so Case A exited in `volume_gate` instead of `nothing named codeo-alice-42 to remove`).
- Non-blocking findings: `NB1` (missing runtime `done --container` check), `NB2` (`shellcheck` SC1010 on unquoted `done` in test loop), `NB3` (`issue.md` drift from adopted intake dossier).
- **Verdict: blocking — back to `/codeo:implement`.**

### Round 2

2026-12-25

- Graded base: `08abfd8396627898cfddc80a59ba39d6b3cc0d70`
- Commit graded: `3b7a658`
- Suites verified:
  - `bash scripts/containers.sh --check` — pass (all managed files `ok`)
  - `bash tools/shellcheck.sh` — pass
  - `bash tests/run.sh` — pass (`164/164`, all cases passed)
  - `bash tests/mac-check.sh` on `studio.lan` (macOS Bash 3.2) — pass (`27/27`, `mac-check: suites ok`)
- Independent QC Review (Round 2): `CLEAR` — verified `B1`, `NB1`, and `NB2` resolved in `3b7a658` (separate `cbin`/`wbin` paths, independent container/volume state, `ssh` assertions, runtime `done 5 --container` check, SC1010 fixed), confirmed via adversarial mutation testing.
- Acceptance criteria (8/8):
  - [x] With a pool holder reporting a worktree, `codeo rm <N> --container` (with and without `--force`) never sends a worktree removal.
  - [x] With only a worktree on the pool host, `codeo rm <N> --container --force` exits non-zero (`nothing named codeo-alice-42 to remove`) and preserves the worktree.
  - [x] With both on the pool host, `codeo rm <N> --container` traverses SSH with `--container`, removes container and volume, and leaves the worktree intact.
  - [x] `codeo shell <N> --container` never opens a worktree shell on a pool host.
  - [x] `codeo open <N> --container` never opens a pool host's worktree; exits 1 with `open does not support pool hosts`.
  - [x] `codeo rm`, `shell`, and `open` with no flag or with `--worktree` behave as before.
  - [x] Tests cover `--container` / `--runtime container` against a worktree holder (both stubbed and end-to-end across `codeo-pool.sh` + `ssh`), plus `done --container`.
  - [x] Man page (`codeo.1`, embedded heredoc) and `shell`/`open`/`rm`/`done` help texts updated and verified.
- Documentation pages changed under `docs/`: none (help texts and `codeo.1` updated).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: blocking finding B1 in `worktree-pool.test.sh` (plus NB1, NB2); routed back to `/codeo:implement` · cost: unavailable · time: unavailable
- 2026-12-25 — QC round 2: clear (`containers`, `shellcheck`, `tests` 164/164, `mac` 27/27, independent QC review CLEAR); forwarded to `/codeo:close` · cost: unavailable · time: unavailable
