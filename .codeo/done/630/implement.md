# Issue #630 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/630 |
| Branch | `fix/630-leftovers-container-runtime-work-sidecars` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-container-runtime-leftovers-630.md` with zero deviations:

- `templates/containers/.devcontainer/codeo-container.sh`:
  - Added `cont_compose_name` and idempotent `cleanup_started_compose` (removing the newly created issue container first when `created_now == 1` so it releases `${name}_default` before `docker compose down`, then tearing down sidecars, networks, and the cached compose file). Wired into `ensure_clone` (no-token clone failure, host-token fallback clone failure, and `check_branch == 1` branch mismatch), `docker_step`, `ensure_container` (`run_rc != 0`), `run_start` (`start_rc != 0`), and the non-zero `EXIT` trap; cleared at the end of `bring_up` after `run_start` succeeds. Non-Compose runs (`cont_compose_started == 0`) are unchanged.
  - Added Bash 3.2-safe case-insensitive `owner_matches <a> <b>` (keeping `owner_is_mine` byte-identical to `codeo`) and switched `apply_container_runtime` cache volume reuse from `! owner_is_mine "$cv_owner"` to `! owner_matches "$cv_owner" "$owner"`, so `--rebuild --override` reuses `$override_owner`'s cache volume while continuing to refuse unlabelled, third-owner, caller-slug-collision, or cross-repo cache volumes.
- `templates/containers/.devcontainer/codeo`:
  - Removed the Compose v2 `^${name}-` name-prefix guess from `cmd_rm`, replaced it with a pure-Bash scan of `resolve_ps_out` for any other container (`other_containers`), and updated `rm_compose_sidecars` to query `docker ps -aq --filter "label=com.docker.compose.project=$name"` when no cached `.compose-$name.yml` exists and `other_containers == 1`.
- Rendered and stamped managed container files via `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (updating `.devcontainer/codeo-container.sh`, `.devcontainer/codeo`, and `templates/containers.manifest`).
- Updated `tests/fixtures/codeo-command-lib.sh` (`rm_stubs`) so `docker ps` honors `label=com.docker.compose.project=` filters.
- Expanded `tests/container-runtime.test.sh` with TDD coverage for all three fixes: `t_failed_clone_tears_down_started_compose_sidecars` (no-token clone failure, host-token fallback failure, `--rebuild` branch mismatch), `t_rebuild_override_reuses_overridden_owners_cache_volume` (override reuse with case-insensitive match, third-owner refusal, caller-slug-collision refusal, wrong-repo refusal), and Compose v1 / custom-named sidecar label teardown + unlabelled `<name>-unrelated` negative assertion in `t_compose_sidecars_start_on_issue_and_teardown_on_rm`.
- Added `changelog.d/630.md`.
- Verified `tests/container-runtime.test.sh`, `tests/owner.test.sh`, `tests/cmd-mode.test.sh`, `tests/containers.test.sh`, `tests/codeo-command-rm.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/gnu-free.test.sh`, `scripts/containers.sh --check`, and `tools/shellcheck.sh` — all green.

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-container-runtime-leftovers-630.md (all targeted tests, containers --check, gnu-free, and shellcheck green) · cost: unavailable · time: unavailable
