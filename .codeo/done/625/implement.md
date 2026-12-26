# Issue #625 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/625 |
| Branch | `fix/625-starting-pool-host-silently-drops` |
| Updated | 2026-12-26 |

## Where this stands

Implemented and verified in `98cce675`. Next: `/codeo:qc`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-pool-start-flags-625.md` (`cc6b49f1`).

Built (`98cce675`):

- **Direct SSH pool start (`templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo`):**
  - `codeo-pool.sh start` now accepts `--engine <claude|agy>`, `--rebuild`, `--allow-privileged`, and `--verbose` (rejecting duplicates, invalid values, and container-only flags with `--runtime worktree`), forwards them to the remote `codeo issue` invocation over the engineer's SSH login, and translates remote exit status 2 into a clear `pool:` error naming the host and forwarded flags and advising `codeo update`.
  - `codeo issue` forwards `--engine "$engine"` (the effective resolved engine), `--rebuild`, `--allow-privileged`, and `--verbose` (when `verbose_on` is true) whenever `picked_host != local`.
- **Host service start (`.devcontainer/scripts/home-launch.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo`):**
  - `codeo-serve.sh` `request()` / `parse_start_request` extends `start` and `start-worktree` to accept optional `[--engine claude|agy]` and `[--verbose]` after `<N> <branch> [<project>]`, passing `CODEO_HOST_MODE` and `CODEO_VERBOSE=1` into `codeo-container.sh` and `codeo-worktree.sh` while clearing any inherited `CODEO_HOST_MODE`/`CODEO_VERBOSE` via `env -u` and keeping `--rebuild` and `--allow-privileged` refused (exit 2, no docker/git calls).
  - `home-launch.sh` accepts `--engine <claude|agy>` and `--verbose` (falling back to `CODEO_HOST_MODE` -> `ANTIGRAVITY_AGENT`/`ANTIGRAVITY_CONVERSATION_ID` -> `claude`, and `CODEO_VERBOSE`), sends them on `start` / `start-worktree`, explicitly refuses `--allow-privileged` and `--rebuild` with clear messages, and detects older `codeo-serve.sh` refusals (`rc == 2` with `serve: refused: usage: start|bad project codename`) to report a clear host-named error advising `codeo update`.
  - `codeo go` (`go_start_container`) forwards `--engine "$engine"` and `--verbose` (when `verbose_on`) to `home-launch.sh start`, and when `--allow-privileged` is passed for a container, probes `home-launch.sh ping` so local fallback still runs without a host service while an active host service refuses cleanly naming the host(s).
- **Docs, man page, templates, and changelog:**
  - Updated help texts in `codeo`, `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, and `docs/quickstart.md`; re-embedded via `bash tools/man-embed.sh`; stamped and rendered via `bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`; added `changelog.d/625.md`.
- **Tests:**
  - Added and verified cases across `tests/codeo-pool.test.sh`, `tests/home-launch.test.sh`, `tests/serve.test.sh`, `tests/serve-multiproject.test.sh`, `tests/worktree-pool.test.sh`, and `tests/codeo-command-go-done-serve.test.sh`.

Documentation pages changed under `docs/`: `docs/quickstart.md` (and `docs/plans/2026-12-25-pool-start-flags-625.md`).

Verification (with `ANTIGRAVITY_*` / `AGY_*` / `JETSKI_*` stripped):

- `bash scripts/containers.sh --check` — exit 0 (all ok)
- `bash tools/man-embed.sh --check` — exit 0
- `bash tools/shellcheck.sh` — exit 0
- `tests/codeo-pool.test.sh` — all cases passed
- `tests/home-launch.test.sh` — all cases passed
- `tests/serve.test.sh` — all cases passed
- `tests/serve-hosts.test.sh` — all cases passed
- `tests/serve-multiproject.test.sh` — all cases passed
- `tests/serve-portable.test.sh` — all cases passed
- `tests/serve-sshd.test.sh` — all cases passed
- `tests/worktree-pool.test.sh` — 9 cases passed
- `tests/codeo-command-go-done-serve.test.sh` — all cases passed
- `tests/containers.test.sh` — all cases passed
- `tests/codeo-help.test.sh` — all cases passed
- `tests/manpage.test.sh` — all cases passed

Deviations from the plan: none.

## Log

- 2026-12-26 — implemented #625 (`98cce675`), all targeted test suites, template/man checks, and shellcheck passed · cost: unavailable · time: unavailable
