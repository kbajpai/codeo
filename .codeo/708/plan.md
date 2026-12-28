# Issue #708 — plan

| | |
|---|---|
| Issue | [#708](https://github.com/kbajpai/codeo/issues/708) — fix(tests): make tests/run.sh pass in the gate's container runner, without network or caller environment |
| Branch | `fix/708-container-tests-no-network-env` |
| Updated | 2026-12-28 |

## Where this stands

Plan complete and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Verified exact reproductions of all 6 failures across the 5 test files on `29da7073`.
- Follows the exact stub/copy pattern already used elsewhere in `tests/worktree-pool.test.sh` (L391, L489, L529, L643) and `tests/meta.test.sh` (L25).
- No production scripts, container network flags, or `ensure_home` download logic are modified.

## Outcome

Plan: `docs/plans/708-container-tests-no-network-env.md`.

**Decisions.**
- Populate missing `ensure_home` base helper scripts in isolated test `CODEO_HOME` / `XDG_DATA_HOME/codeo` directories using stubs (`tests/container-runtime.test.sh`, `tests/pool-scheduling.test.sh`, `tests/ui.test.sh`) or the checkout's own `.sbx/codeo-sandbox.sh` (`tests/worktree-pool.test.sh`).
- Unset `CODEO_IMAGE_DOCKERFILE_SHA256`, `CODEO_IMAGE_REF`, `CLAUDE_CONFIG_DIR`, and `GH_CONFIG_DIR` in `tests/meta.test.sh` so all cases are hermetic regardless of caller or dev-container environment.
- Prove end-to-end compliance using `bash tests/gate-container-real.sh` under the real gate `--network=none` Docker flags.

**Rejected.** Disabling `ensure_home` downloads in `.devcontainer/codeo`, skipping cases when offline, or weakening `--network=none` in `scripts/gate.sh` (all explicitly out of scope / prohibited by issue requirements).

**Documentation.** `docs/plans/708-container-tests-no-network-env.md`.

### Footprint

```
files:      tests/container-runtime.test.sh, tests/pool-scheduling.test.sh, tests/ui.test.sh, tests/worktree-pool.test.sh, tests/meta.test.sh, docs/plans/708-container-tests-no-network-env.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-28 — planned: docs/plans/708-container-tests-no-network-env.md · cost: unavailable
