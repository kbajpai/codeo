# Issue #713 — implement

| | |
|---|---|
| Issue | [#713](https://github.com/kbajpai/codeo/issues/713) — fix(gate): git fails with "dubious ownership" in a container suite when the user IDs differ |
| Branch | `fix/713-fix-gate-git-fails-dubious` |
| Updated | 2026-12-29 |

## Where this stands

All tasks in `docs/plans/713-container-safe-directory.md` completed and committed. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- TDD red confirmed before editing: both `tests/gate-suites.test.sh` and `tests/gate-linux.test.sh` failed with exit 128 (`fatal: detected dubious ownership`) on unmodified scripts.
- Real Docker verification passed for both `USER root` and `USER 1001` (differing from host UID 1000) with zero checkouts left behind.

## Outcome

- **What was built:**
  - `scripts/gate.sh`: passed `-e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e "GIT_CONFIG_VALUE_0=/workspaces/$repo_name"` on `docker run` in `gate_run_container_suite`.
  - `scripts/gate-linux.sh`: passed `-e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e "GIT_CONFIG_VALUE_0=/workspaces/$repo_slug"` on `docker run` in the remote Linux container runner branch.
  - `tests/gate-suites.test.sh`: added `t_container_suite_sets_safe_directory_for_differing_owner` verifying `GIT_TEST_ASSUME_DIFFERENT_OWNER=1 git status`, hardening flags, and checkout cleanup.
  - `tests/gate-linux.test.sh`: extended `t_container_runner_offloads_with_hardening_and_base_dockerfile` to exercise `GIT_TEST_ASSUME_DIFFERENT_OWNER=1 git status` and verify the `safe.directory` env vars.
  - `docs/gate.md`: documented the `safe.directory` behavior and the three cases that still do not work when container and host UIDs differ.
  - `changelog.d/713.md`: added single-bullet changelog fragment.
- **Documentation pages changed:** `docs/gate.md`.
- **Build result:** All configured suites' build commands (`true`) exit 0.
- **Deviations from plan:** None.

## Log

- 2026-12-29 — implemented all tasks from docs/plans/713-container-safe-directory.md · cost: unavailable · time: unavailable
