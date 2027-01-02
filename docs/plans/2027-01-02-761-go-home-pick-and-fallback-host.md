> **REQUIRED SUB-SKILL:** Use `superpowers:subagent-driven-development` (or `superpowers:executing-plans`) to execute this plan task-by-task.

# Issue #761 — Fix `home_pick` Legacy Owner-Slug Detection and `go` Fallback Host Reporting

## Goal

Make `home_pick` recognize caller-owned pre-hash `legacy_owner_slug` home containers (`<codename>-<legacy_owner_slug>-home`) without matching another owner's container, and make `go_start_container` report the actual remote pool host (in both `[7/7] container` and stdout `host:`) whenever its `codeo issue` fallback starts a container or worktree on a pool worker.

## Architecture

```mermaid
flowchart TD
    A["home_pick"] --> B{"CODEO_HOME_CLONE set?"}
    B -->|yes| C["hm_mode=clone"]
    B -->|no| D["docker ps -a"]
    D --> E{"container_name home in listing?"}
    E -->|yes| F["hm_mode=container"]
    E -->|no| G{"legacy_owner_slug home in listing & codeo.owner == caller?"}
    G -->|yes| F
    G -->|no| H{"legacy_name home in listing?"}
    H -->|yes| F
    H -->|no| I["fallback to cwd/proj_path home clone or error"]

    J["go_start_container (codeo issue fallback)"] --> K["pass CODEO_ISSUE_HOST_FILE=hostf to codeo issue"]
    K --> L{"cmd_issue: picked_host != local?"}
    L -->|yes, start rc==0| M["write picked_host to CODEO_ISSUE_HOST_FILE"]
    L -->|no / local / sandbox| N["leave hostf empty"]
    M --> O["go_start_container reads go_host=picked_host; go_name=container_name/worktree"]
    N --> P["go_host=local; go_name=find_container/sandbox/worktree"]
```

1. **`home_pick` in `templates/containers/.devcontainer/codeo`:** After checking `container_name home` and before `legacy_name home`, resolve `raw=$(owner_raw 2>/dev/null) || raw=""` and `lslug=$(legacy_owner_slug "$raw" 2>/dev/null) || lslug=""`. If `"$proj_codename-$lslug-home"` is in the Docker listing and differs from `$name`, inspect its `codeo.owner` label and select `hm_mode=container` only when the label is non-empty and matches `$raw` case-insensitively (never calling `die`).
2. **Host reporting from `cmd_issue` to `go_start_container`:**
   - In `cmd_issue`, when `picked_host != local` and `codeo-pool.sh start` exits 0, write `printf '%s\n' "$picked_host" >"$CODEO_ISSUE_HOST_FILE"` if `CODEO_ISSUE_HOST_FILE` is set.
   - In `go_start_container`, create a temporary `hostf` tracked in `go_host_file` (cleaned up in `cmd_go`'s `EXIT`/`INT`/`TERM` traps and after reading), pass `CODEO_ISSUE_HOST_FILE="$hostf"` to the child `codeo issue` invocation, read back any validated host name (`local` or `serve_valid_name`), and update `go_host`. When `kind == container` and `go_host != local`, derive `go_name=$(container_name "$n")` instead of inspecting local Docker via `find_container "$n"`.
   - Document internal `CODEO_ISSUE_HOST_FILE` alongside `CODEO_ISSUE_QUIET_POOL_NOTE` in `templates/containers/.devcontainer/codeo.1` so `tests/env-docs.test.sh` and `tests/man-embed.test.sh` stay green.
3. **Sync templates and add regression tests:** Run `tools/man-embed.sh` and `scripts/containers.sh --stamp && --force && --check`; add regression tests in `tests/codeo-command-go-done-serve.test.sh` covering caller-owned and foreign-owned `codeo-<legacy_owner_slug>-home` in `home_pick`, and `codeo go` fallback host reporting for remote worker container, remote worker worktree, `--caps` selection, local container, and sandbox; add `changelog.d/761.md`.

## Tech Stack

- Plain Bash 4.3+ (`.devcontainer/codeo`) and BSD-portable tools (`tests/gnu-free.test.sh`, `tools/shellcheck.sh`)
- `tools/man-embed.sh` and `scripts/containers.sh` template sync pipeline
- `tests/codeo-command-go-done-serve.test.sh`

## Global Constraints

- Plain bash only; no Python in committed files.
- Always run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, and `bash scripts/containers.sh --check` after editing `templates/containers/.devcontainer/codeo` or `codeo.1`.
- Preserve `t_go_fallback_prints_no_pool_note` and existing `CODEO_ISSUE_QUIET_POOL_NOTE` semantics.
- No pages under `docs/` move (`templates/containers/.devcontainer/codeo.1` internal env list and `changelog.d/761.md` are updated).

## File Structure

- `templates/containers/.devcontainer/codeo` — update `home_pick`, `cmd_issue`, `go_start_container`, `cmd_go` traps, and re-embedded man page.
- `templates/containers/.devcontainer/codeo.1` — add `CODEO_ISSUE_HOST_FILE` to the internal env list.
- `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1` — synced by `tools/man-embed.sh` and `scripts/containers.sh`.
- `tests/codeo-command-go-done-serve.test.sh` — add regression tests for `home_pick` legacy owner-slug (owned & foreign) and `codeo go` fallback host reporting (remote container, remote worktree, `--caps`, local, sandbox).
- `changelog.d/761.md` — single-line changelog entry.

## Tasks

- [ ] **Task 1 — Update `home_pick`, `cmd_issue`, `go_start_container`, and `codeo.1`, then sync templates**
  - Update `home_pick` to check `legacy_owner_slug` home container with caller `codeo.owner` verification without calling `die`.
  - Update `cmd_issue` to write `$picked_host` to `$CODEO_ISSUE_HOST_FILE` on successful remote pool start.
  - Update `go_start_container` and `cmd_go` traps to pass/read/clean `CODEO_ISSUE_HOST_FILE`, set `go_host`, and use `container_name "$n"` when `kind == container && go_host != local`.
  - Add `CODEO_ISSUE_HOST_FILE` to `templates/containers/.devcontainer/codeo.1` internal env list.
  - Run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
  - Proof of done: `bash scripts/containers.sh --check && bash tests/man-embed.test.sh && bash tests/env-docs.test.sh && bash tools/shellcheck.sh .devcontainer/codeo` exits 0.

- [ ] **Task 2 — Add regression tests and changelog entry**
  - Add tests in `tests/codeo-command-go-done-serve.test.sh`:
    1. `t_home_pick_legacy_owner_slug_home_container`: caller-owned `codeo-alice-home` selects `hm_mode=container` (does not fall back to host clone); foreign-owned `codeo-alice-home` (`codeo.owner=bob`) or unlabelled `codeo-alice-home` is NOT selected by `home_pick`.
    2. `t_go_fallback_reports_remote_pool_host`: `codeo go 5 --host spark` (container and `--worktree`) and `codeo go 5 --caps gpu` taking the `codeo issue` fallback (`hl_rc=3`) report `started ... on spark` in `[7/7] container` (with `CODEO_PROGRESS=1`) and `host: spark` on stdout; local fallback and `--sandbox` continue to report `host: local`.
  - Write `changelog.d/761.md`.
  - Proof of done: `bash tests/codeo-command-go-done-serve.test.sh && bash tests/man-embed.test.sh && bash tests/env-docs.test.sh && bash tests/template-manifest.test.sh && bash tests/containers.test.sh && bash tests/gnu-free.test.sh && bash tests/pipefail-safe.test.sh && bash tests/system-path.test.sh && bash tests/changelog.test.sh && bash tools/shellcheck.sh .devcontainer/codeo tests/codeo-command-go-done-serve.test.sh` all exit 0.
