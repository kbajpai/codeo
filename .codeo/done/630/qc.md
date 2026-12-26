# Issue #630 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/630 |
| Branch | `fix/630-leftovers-container-runtime-work-sidecars` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 is clear on `fb7966cd`. Next is `/codeo:close` / `codeo gate`.

## Questions

None.

## Notes

- Inspected full diff `ab7bce75..fb7966cd` across `templates/`, `.devcontainer/`, `tests/`, and `changelog.d/630.md` against all three acceptance criteria and Bash 3.2 / BSD portability rules.
- Full Linux (`tests/run.sh`) and macOS (`tests/mac-check.sh`) suites run in `codeo gate` before merge.

## Outcome

### Round 1 — 2026-12-25

Graded base: ab7bce75d05d8d399a977f8b24f4619df068a2cd

Graded commit: `fb7966cd`.

#### Commands

- `bash scripts/containers.sh --check`: all 21 managed files `ok`, exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/container-runtime.test.sh`: `all cases passed`, exit 0.
- `bash tests/owner.test.sh`: `all cases passed`, exit 0.
- `bash tests/cmd-mode.test.sh`: `all cases passed`, exit 0.
- `bash tests/containers.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command-rm.test.sh`: `all cases passed`, exit 0.
- `bash tests/codeo-command-go-done-serve.test.sh`: `all cases passed`, exit 0.
- `bash tests/gnu-free.test.sh`: `all cases passed`, exit 0.
- `bash scripts/dossier-check.sh .codeo/630`: exit 0.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| A failed clone leaves no sidecar container or network from that start | met | `templates/containers/.devcontainer/codeo-container.sh` (`cleanup_started_compose` invoked from `ensure_clone` on no-token clone failure, host-token fallback clone failure, and `check_branch == 1` branch mismatch, plus `docker_step`, `ensure_container`, `run_start`, and non-zero `EXIT` trap; removes newly created container before `teardown_compose` so `${name}_default` has no active endpoints), `tests/container-runtime.test.sh` (`t_failed_clone_tears_down_started_compose_sidecars`) |
| `--rebuild --override` either reuses the cache volume or names why it cannot | met | `templates/containers/.devcontainer/codeo-container.sh` (`owner_matches` + `apply_container_runtime` checking `owner_matches "$cv_owner" "$owner"` and `cv_repo == repo_id`, while preserving `owner_is_mine` parity with `codeo`), `tests/container-runtime.test.sh` (`t_rebuild_override_reuses_overridden_owners_cache_volume`) |
| The name hint is correct or omitted | met | `templates/containers/.devcontainer/codeo` (`cmd_rm` pure-Bash `other_containers` scan replacing Compose v2 `^${name}-` guess; `rm_compose_sidecars` querying `docker ps -aq --filter "label=com.docker.compose.project=$name"` when cached compose file is absent), `tests/fixtures/codeo-command-lib.sh`, `tests/container-runtime.test.sh` (`t_compose_sidecars_start_on_issue_and_teardown_on_rm`) |

#### Findings

None.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — round 1: clear on fb7966cd · cost: unavailable · time: unavailable
