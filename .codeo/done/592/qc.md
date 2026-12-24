# Issue #592 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/592 |
| Branch | `feat/592-configurable-container-runtime` |
| Updated | 2026-12-24 |

## Where this stands

Round 2 is clear on `4d9a530`. Next is `/codeo:close` / `codeo gate`.

## Questions

None.

## Notes

- Independent adversarial review (`research` subagent) ran 2 passes (`a2acb49` -> `73eb5a7`). All 7 Round 1 blocking findings (base-branch GCP allowlist precedence + fail-closed `docker rm -f`/sidecar teardown on failed start + mounted gcloud/envFile project check, `privileged.json` symlink/0600 enforcement, strict path/`//`/`~//` & duplicate cache volume & owner/repo label verification, `base_checkout_dir` origin matching + `refs/remotes/origin/<base>` regular-blob enforcement + `envFile` symlink/tracked refusal, `serve_home` Compose cache & fallback teardown without cache file, strict IPv4/port bounds, Bash 3.2 portability & expanded test coverage) and Non-Blocking #1–#7 were resolved and verified clear.
- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh` on `studio.lan`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-24

Graded base: a711dc334815b7a738248a53d5e46a1abeda4aec

Graded commit: `73eb5a7`.

#### Commands

- `bash tools/man-embed.sh --check`: exit 0.
- `bash scripts/containers.sh --check`: all 21 managed files `ok`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/container-config.test.sh`: `all cases passed`, exit 0.
- `bash tests/container-runtime.test.sh`: `all cases passed`, exit 0.
- `bash tests/cmd-mode.test.sh`: `all cases passed`, exit 0.
- `bash tests/containers.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command-rm.test.sh`: `all cases passed`, exit 0.
- `bash tests/readme.test.sh`: `all cases passed`, exit 0.
- `bash tests/gnu-free.test.sh`: `all cases passed`, exit 0.
- `bash tests/owner.test.sh`: `all cases passed`, exit 0.
- `bash tests/release.test.sh`: `all cases passed`, exit 0.
- `bash tests/doctor.test.sh`: `all cases passed`, exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| `.codeo/config.json` accepts and validates `container.*` (`memory`, `cpus`, `shmSize`, `ports`, `devices`, `dockerSocket`, `mounts`, `cacheVolumes`, `envFile`, `composeFile`) and fails clearly in `/codeo:doctor` on invalid shapes or values | met | `lib/config-keys.tsv`, `lib/container-config.sh`, `scripts/doctor.sh` (`container-config` row), `tests/container-config.test.sh` |
| Issue containers launched by `codeo issue` honor configured resource limits, port mappings, `envFile`, and shared `cacheVolumes` (verified to persist across separate issue containers of the same project/owner) | met | `templates/containers/.devcontainer/codeo-container.sh` (`prepare_container_config`, `apply_container_runtime`), `tests/container-runtime.test.sh` |
| Privileged options (`dockerSocket`, `devices`, host `mounts`) are read only from committed base-branch config and are refused unless explicitly opted in on the host via user config (`${XDG_CONFIG_HOME:-~/.config}/codeo/privileged.json`) or `--allow-privileged` | met | `base_file_read` (`refs/remotes/origin/<base>` regular blob only), `privileged_opt_in` (0600, non-symlink), `--allow-privileged` flag in `codeo` & `codeo-container.sh`, `tests/container-runtime.test.sh` |
| When `composeFile` is configured, `codeo issue` starts isolated per-issue sidecar services reachable from the issue container, and `codeo rm` / `codeo done` tears down those sidecar containers and networks cleanly | met | `apply_container_runtime`, `teardown_compose`, `rm_compose_sidecars` in `codeo` & `codeo-container.sh`, `tests/container-runtime.test.sh` |
| When GCP allowlist settings are configured (or GCP credentials are mounted), container start and `/codeo:doctor` fail closed if the active GCP project is outside the allowed dev/sandbox project list | met | `.devcontainer/scripts/gcp-guard.sh`, `.devcontainer/scripts/devcontainer-start.sh`, `check_host_gcp_guard` + failed-start `docker rm -f` in `codeo-container.sh`, `scripts/doctor.sh` (`cloud-gcp` row), `tests/container-config.test.sh`, `tests/container-runtime.test.sh` |
| Existing repositories with no `container` section in `.codeo/config.json` continue to behave identically to `v1.8.0` | met | No-`jq` fast path in `codeo-container.sh`, silent absent `container` check in `doctor.sh`, `t_backward_compat_without_container_section_needs_no_jq`, existing test suites green |

#### Findings

None (all Round 1 review findings resolved on `73eb5a7`).

#### Non-blocking notes

- `templates/containers/.devcontainer/codeo-container.sh`: cache volume reuse checks `owner_is_mine` without `$override_owner` (fails closed on `--rebuild --override` for another owner's container).
- `templates/containers/.devcontainer/codeo-container.sh`: if `ensure_clone` fails after Compose sidecars start, sidecars remain until `codeo rm`.
- `templates/containers/.devcontainer/codeo`: sidecar name hint matches Compose v2 `^${name}-` naming when the cached compose file is absent.

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-24

Graded base: a711dc334815b7a738248a53d5e46a1abeda4aec

Graded commit: `4d9a530`.

#### Commands

- `bash scripts/containers.sh --check`: all 21 managed files `ok`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/host-launch.test.sh`: `all cases passed`, exit 0.
- `bash tests/container-runtime.test.sh`: `all cases passed`, exit 0.
- `bash tests/release.test.sh`: `all cases passed`, exit 0.
- `bash tests/gnu-free-release.test.sh`: `all cases passed`, exit 0.

#### Findings

None (fixed `t_quiet_failed_chown_names_the_step` by keeping `docker_step`'s `die` in the parent shell via `created_cleanup_name` instead of a subshell).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-24 — round 1: clear on 73eb5a7 (after 2 independent review passes) · cost: unavailable · time: unavailable
- 2026-12-24 — round 2: clear on 4d9a530 (gate fix for `host-launch.test.sh` `chown` error line) · cost: unavailable · time: unavailable
