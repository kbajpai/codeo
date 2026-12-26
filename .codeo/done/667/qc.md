# Issue #667 — qc

| Field | Value |
|---|---|
| Issue | #667 |
| Branch | fix/667-preserve-legacy-serve-volume-compatibility |
| Step | qc |
| Date | 2026-12-26 |

## Where this stands

Round 1 clear — forward to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2026-12-26

Graded base: 7d39fe7f2b9e630832b0e1e059f6deb504fb44c8

#### Scope
`bash scripts/scope.sh origin/main HEAD`:
`suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.

#### Checks & Suites
- `bash scripts/containers.sh --check`: exit 0 (all 22 managed files + `templates/containers.manifest` ok)
- `bash tools/shellcheck.sh`: exit 0 (0 warnings)
- `bash tests/env-docs.test.sh`: `all cases passed`
- `bash tests/git-env.test.sh`: `all cases passed`
- `bash tests/gnu-free.test.sh`: `all cases passed`
- `bash tests/serve.test.sh`: `all cases passed`
- `bash tests/codeo-pool.test.sh`: `all cases passed`
- `bash tests/serve-multiproject.test.sh`: `all cases passed`
- `bash tests/container-runtime.test.sh`: `all cases passed`
- `bash tests/cmd-mode.test.sh`: `all cases passed`
- `bash tests/serve-portable.test.sh`: `all cases passed`
- `bash scripts/overlap.sh --outside 667`: empty (0 paths outside footprint)

#### Acceptance Criteria

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1 | Legacy unhashed serve volume matching caller's `authorized_keys` succeeds in `hosts`, `check`, `sync`, and `add`/key lookup | met | `tests/serve.test.sh` (`t_legacy_serve_volume_check_install_migration_and_collision_refusal`), `tests/codeo-pool.test.sh` (`t_legacy_serve_volume_fallback_in_hosts_sync_and_add_and_refuses_foreign`) |
| 2 | `codeo serve install` migrates verified legacy serve volume into hashed volume without rotating SSH key or breaking pool workers | met | `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_install`, `migrate_script`), `tests/serve.test.sh` (`t_legacy_serve_volume_check_install_migration_and_collision_refusal` step 3) |
| 3 | Colliding legacy serve volume not matching caller's `authorized_keys` (or conflicting `codeo.owner` / `serve.conf` owner) is refused | met | `legacy_volume_owned` / `legacy_serve_volume_owned` across all 3 scripts; verified in `tests/serve.test.sh`, `tests/codeo-pool.test.sh`, `tests/serve-multiproject.test.sh`, `tests/container-runtime.test.sh` |
| 4 | `codeo-container.sh` home mount and `codeo-serve.sh check` handle upgraded controller cleanly (including pre-`id_ed25519.pub` fallback) | met | `templates/containers/.devcontainer/codeo-container.sh` (`resolve_home_serve_volume`), `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_check`), `tests/container-runtime.test.sh` (`t_home_mounts_verified_legacy_serve_volume_and_refuses_foreign`) |
| 5 | Secondary project legacy serve volumes synced/migrated cleanly without adopting foreign ones | met | `templates/containers/.devcontainer/codeo-pool.sh` (`sync_pool`), `templates/containers/.devcontainer/codeo-serve.sh` (`cmd_sync`), `tests/serve-multiproject.test.sh` (`t_pool_sync_updates_verified_legacy_secondary_volume_and_skips_foreign`), `tests/serve.test.sh` step 2b |
| 6 | Regression tests added and pass on Linux and macOS | met | All new tests pass locally with portable `serve-portable.test.sh`; full Linux + macOS (`studio.lan`) validation enforced by `codeo gate` |

#### Independent Review & Findings
- Independent review identified two blocking findings (missing `path=` in `serve.test.sh`'s `serve.conf` for macOS hermeticity; missing `serve.conf` `owner=` guard and pre-`id_ed25519.pub` fallback in `codeo-container.sh`) and minor cleanups (dead legacy branch in `controller_pubkey`, `serve sync` test coverage, `XDG_DATA_HOME` unset in `serve-multiproject.test.sh`). All were fixed and re-verified on the current HEAD.
- Remaining findings:
  - F1 (non-blocking, `/codeo:implement`): If a controller already ran `codeo home` on `v1.11.0` before this fix (auto-creating an empty hashed volume), `codeo serve check` / `codeo serve install` still recover it cleanly by migrating the legacy volume into the empty hashed volume, while `codeo-pool.sh` and `codeo-container.sh` fast-path on `docker volume inspect` without spawning an extra `docker run` per call.

#### Documentation
- No documentation pages moved: `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, and `docs/uninstalling.md` already use generic `<codename>-serve-<owner>` naming.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — QC round 1 clear (independent review findings resolved and re-verified; all targeted suites and shellcheck green) · cost: unavailable · time: unavailable
