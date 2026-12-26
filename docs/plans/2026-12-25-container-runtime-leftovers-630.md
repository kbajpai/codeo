# Implementation Plan: Container Runtime Leftovers (`#630`)

## Problem

Three small leftovers were noted in `#592` (`qc.md` non-blocking notes) and triaged as `#630`:

1. **Stray Compose sidecars after a failed clone:** In `templates/containers/.devcontainer/codeo-container.sh`, `apply_container_runtime` starts per-issue Compose sidecars (`cont_compose_started=1`) before `docker run`, `ensure_clone`, and `run_start`. Failures in `docker run`, root `chown` (`docker_step`), and `run_start` already tear down the sidecars, but failures in `ensure_clone` (both `git clone` failure paths and `check_branch == 1` branch mismatch) call `die` directly without tearing down the newly started sidecar containers or network.
2. **Cache volume reuse ignores `--override`:** In `apply_container_runtime`, shared cache volume reuse checks `! owner_is_mine "$cv_owner"`, ignoring `$override_owner` even though `ensure_container` already set `owner=$override_owner` and `slug=$(owner_slug "$owner")` (matching `check_volume` and image reuse). Consequently, `--rebuild --override` on another owner's container fails when that owner's cache volume already exists.
3. **Sidecar name hint assumes Compose v2 naming:** In `templates/containers/.devcontainer/codeo`, when `.compose-<name>.yml` is absent, `cmd_rm` sets `compose_hint=1` via `grep -q "^${name}-" <<<"$resolve_ps_out"`. That misses Compose v1 (`<name>_<service>_1`) and custom `container_name:` sidecars, while falsely matching any unlabelled container whose name happens to begin with `<name>-`.

## Changes

1. **Failed-clone / post-sidecar teardown (`templates/containers/.devcontainer/codeo-container.sh`):**
   - Track `cont_compose_name` alongside `cont_compose_started` (initialized/reset in `prepare_container_config`, set when `docker compose up` succeeds).
   - Add an idempotent `cleanup_started_compose` helper that, when `cont_compose_started == 1 && -n "$cont_compose_name"`, removes the newly created issue container if `created_now == 1` (detaching it from `${name}_default` so Docker can remove the Compose network cleanly), resets `created_now=0`, runs `teardown_compose "$cont_compose_name"`, and clears `cont_compose_started=0; cont_compose_name=""`.
   - Call `cleanup_started_compose` on all failure paths in `ensure_clone` (no-token clone failure, host-token fallback clone failure, and `check_branch == 1` branch mismatch), as well as in `docker_step`, `ensure_container` (`run_rc != 0`), `run_start` (`start_rc != 0`), and the `EXIT` trap when `cap_rc -ne 0`.
   - Clear `cont_compose_started=0; cont_compose_name=""` at the end of `bring_up` once `run_start` succeeds so a successful start never tears down sidecars on exit.
   - Leave non-Compose runs (`cont_compose_started == 0`) completely unchanged.

2. **Consistent `--override` cache volume reuse (`templates/containers/.devcontainer/codeo-container.sh`):**
   - Add a Bash 3.2-safe case-insensitive `owner_matches <a> <b>` helper using `LC_ALL=C tr '[:upper:]' '[:lower:]'`.
   - In `apply_container_runtime`, verify `owner_matches "$cv_owner" "$owner"` (where `$owner` is already `$override_owner` on `--override` and `$(owner_raw)` otherwise) and `[[ "$cv_repo" == "$(repo_id)" ]]`.
   - Reuses the overridden owner's existing cache volume cleanly on `--rebuild --override` while continuing to refuse unlabelled, third-owner, caller-slug-collision, or cross-repo cache volumes with a clear error message.

3. **Label-based sidecar detection without Compose v2 name guess (`templates/containers/.devcontainer/codeo`):**
   - Remove `compose_hint` and `grep -q "^${name}-" <<<"$resolve_ps_out"` from `cmd_rm`.
   - Scan `resolve_ps_out` in pure Bash for any non-empty container name other than `$name` (`other_containers=0|1`), avoiding extra Docker calls when no other containers exist on the host (preserving single-container `codeo rm` call sequences).
   - Update `rm_compose_sidecars` so that when no cached `.compose-$name.yml` file exists and `other_containers == 1`, it queries `docker ps -aq --filter "label=com.docker.compose.project=$name"` and only tears down when labelled sidecar containers are actually present. This handles Compose v2, Compose v1, and custom `container_name:` sidecars without false positives on unlabelled `<name>-*` containers.
   - Update `rm_stubs` in `tests/fixtures/codeo-command-lib.sh` so `docker ps` respects `label=com.docker.compose.project=` filters (returning empty unless populated) instead of dumping unrelated `psnames` entries.

4. **Template sync, tests, and changelog:**
   - Run `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` to update `.devcontainer/codeo-container.sh`, `.devcontainer/codeo`, and `templates/containers.manifest`.
   - Add/update tests in `tests/container-runtime.test.sh` covering:
     1. Failed clone (and branch mismatch) after Compose sidecars start tears down the newly created container, sidecars, Compose network, and cached compose file (with both no-token and fallback paths verified).
     2. `--rebuild --override` on another owner's container reuses that owner's existing cache volume (including case-insensitive owner label), while refusing unlabelled, third-owner, or wrong-repo cache volumes.
     3. `codeo rm` without a cached compose file tears down Compose v1 (`<name>_postgres_1`) and custom-named sidecars matched by `label=com.docker.compose.project=<name>`, and does NOT invoke `docker compose down` for an unlabelled `<name>-unrelated` container.
   - Add `changelog.d/630.md`.

## Verification

- `bash tests/container-runtime.test.sh`
- `bash tests/cmd-mode.test.sh`
- `bash tests/containers.test.sh`
- `bash tests/codeo-command-rm.test.sh`
- `bash tests/owner.test.sh`
- `bash scripts/containers.sh --check`
- `bash tools/shellcheck.sh`
- `bash scripts/dossier-check.sh .codeo/630`
