# Issue #761 — implement

| | |
|---|---|
| Issue | #761 |
| Branch | `fix/761-fix-go-home-pick-misses` |
| Step | implement |
| Status | complete |

## Where this stands

All tasks in `docs/plans/2027-01-02-761-go-home-pick-and-fallback-host.md` and PR #779 gate-failure fixes are implemented, verified, and pushed; ready for `/codeo:qc` Round 2.

## Questions

None.

## Outcome

### Round 1

- **Plan executed:** `docs/plans/2027-01-02-761-go-home-pick-and-fallback-host.md`
- **Task 1 — `templates/containers/.devcontainer/codeo`, `codeo.1`, and template sync:**
  - Updated `home_pick` to check caller-owned pre-hash `legacy_owner_slug` home containers (`$proj_codename-$lslug-home`) with case-insensitive `codeo.owner` matching without calling `die`, rejecting foreign-owned and unlabelled containers.
  - Updated `cmd_issue` to write `$picked_host` to `$CODEO_ISSUE_HOST_FILE` when a remote pool start exits 0.
  - Updated `go_start_container` and `cmd_go` traps to pass, read, validate, and clean up `CODEO_ISSUE_HOST_FILE`, update `go_host`, and use `container_name "$n"` for remote containers instead of local `find_container "$n"`.
  - Documented internal `CODEO_ISSUE_HOST_FILE` in `templates/containers/.devcontainer/codeo.1` and ran `tools/man-embed.sh`, `scripts/containers.sh --stamp`, `--force`, and `--check`.
- **Task 2 — Tests and changelog:**
  - Added `t_home_pick_legacy_owner_slug_home_container` (caller-owned, foreign-owned, unlabelled) and `t_go_fallback_reports_remote_pool_host` (`--host spark` container & worktree, `--caps gpu`, `--host local`, `--sandbox`) to `tests/codeo-command-go-done-serve.test.sh`.
  - Added `changelog.d/761.md`.
- **Verification:** `tools/shellcheck.sh`, `scripts/containers.sh --check`, `tests/codeo-command-go-done-serve.test.sh`, `tests/man-embed.test.sh`, `tests/env-docs.test.sh`, `tests/template-manifest.test.sh`, `tests/containers.test.sh`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`, and `tests/changelog.test.sh` all passed.

### Round 2
(send-back from close.md round 2)

- **Addresses `codeo gate` `tests` failure (`codeo-command.test.sh` & `codeo-help.test.sh`):**
  - Wrapped `# go_host_file:` comment in `templates/containers/.devcontainer/codeo` under 120 columns (and guarded `CODEO_ISSUE_HOST_FILE` write/read with `|| true` / `|| started_host=""`), then re-stamped and synced `.devcontainer/codeo` and `templates/containers.manifest`.
  - Added internal `CODEO_ISSUE_HOST_FILE` to the internal-variable skip list in `tests/codeo-help.test.sh:109` (matching `CODEO_UPDATE_REMOTE`) and added `tests/codeo-help.test.sh` to `plan.md`'s footprint.
- **Verification:** `scripts/containers.sh --check`, `tools/shellcheck.sh .devcontainer/codeo`, `tests/codeo-command.test.sh`, `tests/codeo-help.test.sh`, `tests/man-embed.test.sh`, `tests/env-docs.test.sh`, and `tests/template-manifest.test.sh` all passed.

## Log

- 2027-01-02 — implement round 2 complete (fixed 120-col comment + codeo-help internal var list) · cost: codeo 1.15.0 · 62m · gemini-4-neon-high 352k in + 25.9M cached / 91k out · gemini-helium-tiered-xhigh 275k in + 3.9M cached / 77k out ·  · time: model 9m00s · tools 8m54s · network 2m37s · engineer 0m00s · idle 41m38s · wall 62m09s · on unrecorded

- 2027-01-02 — implement round 1 complete (Tasks 1–2) · cost: codeo 1.15.0 · 44m · gemini-4-neon-high 306k in + 20.3M cached / 81k out · gemini-helium-tiered-xhigh 144k in + 2.2M cached / 49k out ·  · time: model 7m40s · tools 8m01s · network 2m06s · engineer 0m00s · idle 26m08s · wall 43m55s · on unrecorded
