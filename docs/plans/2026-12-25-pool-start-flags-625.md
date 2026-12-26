# Implementation Plan: Forward or Refuse Start Flags on Pool Hosts (`#625`)

## Problem

When a start targets a remote pool host or host service, four flags are silently dropped:

1. **Direct SSH pool start (`codeo issue` -> `codeo-pool.sh start`)**: `cmd_issue` passes only `--project`, `--runtime`, `<host>`, `<N>`, and `<branch>` to `codeo-pool.sh start`, and `codeo-pool.sh start` accepts no other flag. `--engine` (and the effective engine resolved by `engine_resolve`), `--rebuild`, `--allow-privileged`, and `--verbose` (or `CODEO_VERBOSE`) never reach the pool worker.
2. **Host service / pool start (`codeo go` or `/codeo:init` -> `.devcontainer/scripts/home-launch.sh` -> `codeo-serve.sh request`)**:
   - The effective engine is never transmitted over the host service protocol, so an issue container can come up under a different engine than the session or `codeo go --engine` invocation that started it (#568 Q6 follow-up).
   - `--verbose` / `CODEO_VERBOSE` on `codeo go` is not forwarded to `codeo-serve.sh` (`do_start` / `do_start_worktree`).
   - `--allow-privileged` on `codeo go` is silently ignored when the start runs through the host service instead of local fallback (and `codeo-serve.sh` must never accept `--allow-privileged` over the home container's forced-command key, keeping privileged opt-in unchanged per #610).
3. **Older pool hosts**: Neither `codeo-pool.sh start` nor `home-launch.sh` translates an older host's usage refusal into a clear error naming the host and advising `codeo update`.

## Changes

1. **Direct SSH pool start (`templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo`):**
   - In `codeo-pool.sh` `cmd_start` (and `main` arg-count bound `<= 12`, usage/help text):
     - Accept optional `--engine <claude|agy>`, `--rebuild`, `--allow-privileged`, and `--verbose` (each at most once; validated strictly; `--rebuild` and `--allow-privileged` refused with exit 2 when `--runtime worktree`).
     - Append the corresponding fixed literal flags to the remote `codeo ${pflag}issue $n $branch --$runtime --yes...` invocation over the engineer's own SSH login.
     - Capture SSH exit code: when `rc == 2` (remote `codeo` rejected a flag), `die` with a clear message naming `<host>` and the forwarded flags, advising `codeo update` on `<host>`.
   - In `codeo` `cmd_issue`:
     - When `picked_host != local`, pass `--engine "$engine"` (the resolved engine in effect), plus `--rebuild` when set, `--allow-privileged` when set, and `--verbose` when `verbose_on` is true, to `codeo-pool.sh start`.
2. **Host service protocol (`templates/containers/.devcontainer/codeo-serve.sh`, `.devcontainer/scripts/home-launch.sh`, `templates/containers/.devcontainer/codeo`):**
   - In `codeo-serve.sh` `request()` / `parse_start_request`:
     - Extend `start` and `start-worktree` to accept optional `[--engine claude|agy]` and `[--verbose]` after `<N> <branch> [<project>]` (strictly validated; at most once each; `--rebuild`, `--allow-privileged`, and any unknown/extra token remain refused with exit 2 and zero docker/git execution).
     - Keep backward compatibility when older clients omit `--engine` and `--verbose` (falls back to the host's saved engine file, else `claude`).
     - In `do_start` and `do_start_worktree`, clear `CODEO_HOST_MODE` and `CODEO_VERBOSE` with `env -u` and pass `CODEO_HOST_MODE=<engine>` and/or `CODEO_VERBOSE=1` only when requested.
   - In `.devcontainer/scripts/home-launch.sh`:
     - Accept `--engine <claude|agy>` and `--verbose` on `start`, and explicitly refuse `--allow-privileged` and `--rebuild` with clear `home-launch: refused:` messages naming `--host` when provided (exit 1, zero SSH calls).
     - Resolve the effective engine for `start` from `--engine` > `CODEO_HOST_MODE` > `ANTIGRAVITY_AGENT`/`ANTIGRAVITY_CONVERSATION_ID` (`agy`) > `claude` (refusing invalid `CODEO_HOST_MODE`), and honor `CODEO_VERBOSE` (non-empty and `!= 0`).
     - Always send `--engine <engine>` (and `--verbose` when enabled) in the SSH `start` / `start-worktree` command (after optional `<project>`).
     - In both pool and single-host start paths, if SSH exits 2 and stderr contains `serve: refused: usage: start` or `serve: refused: bad project codename`, emit a clear `home-launch: refused: <host> rejected the start flags (it may be running an older codeo; run codeo update on <host>)` message and exit 1.
   - In `codeo` `go_start_container`:
     - Always pass `--engine "$engine"` to `home-launch.sh start`, and pass `--verbose` when `verbose_on` is true.
     - When `go_allow_priv` is set (`--allow-privileged`) and `kind == container`: probe `home-launch.sh ping` first. If no host service is configured or reachable (exit 3 or 127), fall through to local `codeo issue --allow-privileged` as before. If a host service/pool answers (exit 0), refuse via `go_fail container` with a clear message naming the host (`$go_req_host` or answering pool hosts) explaining that `--allow-privileged` cannot be sent through the host service and pointing to `privileged.json` or `codeo issue ... --allow-privileged`. If `ping` fails otherwise (e.g. exit 1), fail cleanly via `go_fail container`.
3. **Help, man page, docs, and template sync:**
   - Update `templates/containers/.devcontainer/codeo` help texts (`issue`, `go`, `home`, `engine`), `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, and `docs/quickstart.md` so none claim that `--engine`, `--rebuild`, `--allow-privileged`, or `--verbose` are silently dropped on pool/host-service starts.
   - Re-embed the man page via `bash tools/man-embed.sh` and re-stamp/render via `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
4. **Tests:**
   - `tests/codeo-pool.test.sh`: test `codeo-pool.sh start` forwarding `--engine`, `--rebuild`, `--allow-privileged`, and `--verbose`, rejecting container-only flags with `--runtime worktree`, and reporting a clear host-named error when remote `codeo` exits 2 (older host).
   - `tests/worktree-pool.test.sh`: test `codeo issue` placed on a remote pool host (`--host` and `--caps`) forwarding `--engine`, `--rebuild`, `--allow-privileged`, and `--verbose` (plus `CODEO_VERBOSE=1` and saved/env engine), and failing clearly on an older host.
   - `tests/serve.test.sh` & `tests/serve-multiproject.test.sh`: test `codeo-serve.sh request` accepting `--engine claude|agy` and `--verbose` (with and without `<project>`, on both `start` and `start-worktree`), passing `CODEO_HOST_MODE` and `CODEO_VERBOSE=1` (overriding host saved engine and clearing leaked env vars), preserving backward compatibility without flags, and still refusing `--rebuild`, `--allow-privileged`, bad engine values, and duplicates.
   - `tests/home-launch.test.sh`: update exact-match tests for `--engine claude`, add tests for `--engine agy`, `CODEO_HOST_MODE`, `ANTIGRAVITY_AGENT`, `--verbose`/`CODEO_VERBOSE`, refusing `--allow-privileged` and `--rebuild`, and older-host refusal naming the host (both pool and single-host).
   - `tests/codeo-command-go-done-serve.test.sh`: update exact-match `home-launch.sh start` assertions for `--engine claude`, add tests for `codeo go --engine agy`, `codeo go --verbose`, `codeo go --allow-privileged` (refused when host service answers, naming the host; works on local fallback when exit 3), and older-host refusal bubbling up clearly.
5. **Changelog (`changelog.d/625.md`):**
   - Add a `Fixed` release-note fragment for `#625`.

## Verification

- Targeted suites (with `ANTIGRAVITY_*` / `AGY_*` / `JETSKI_*` stripped):
  - `tests/codeo-pool.test.sh`
  - `tests/serve.test.sh`, `tests/serve-hosts.test.sh`, `tests/serve-multiproject.test.sh`, `tests/serve-portable.test.sh`, `tests/serve-sshd.test.sh`
  - `tests/home-launch.test.sh`
  - `tests/worktree-pool.test.sh`
  - `tests/codeo-command-go-done-serve.test.sh`
  - `tests/containers.test.sh`
  - `tests/manpage.test.sh`, `tests/codeo-help.test.sh`
- `bash scripts/containers.sh --check`
- `bash tools/man-embed.sh --check`
- `bash tools/shellcheck.sh`
- `bash scripts/dossier-check.sh .codeo/625`
