# Plan: Status Table for `codeo serve hosts` (#601)

## Protocol Decision

Add a new strictly read-only `info` request to `codeo-serve.sh request` (`SSH_ORIGINAL_COMMAND='info'`, zero arguments) rather than altering `ping`, so all existing `ping` callers (`home-launch.sh`, `doctor.sh`, tests) remain 100% unchanged:

```text
serve: info
docker=<ok|missing|unavailable>
running=<N|->
stopped=<N|->
platform=<os/arch>
codeo=<version|unknown>
```

- `apply_host_env` runs first; `owner` is read from `serve.conf` (never `gh`).
- `CONTAINERS` counts all containers labeled `codeo.owner` matching `serve.conf`'s `owner` (case-insensitively) across all projects, split into `running` and `stopped` (rendered as e.g. `2 running, 1 stopped`, `1 running`, `0`, or `-`).
- Older workers that refuse `info` with exit 2 (`unknown request`) automatically fall back to `ping`; a `serve: ok` answer renders `STATUS=up` with `-` for `DOCKER`, `CONTAINERS`, `PLATFORM`, and `CODEO`.

## Host Probing (`codeo-pool.sh hosts [--plain]`)

- `hosts --plain` prints today's plain lines and runs zero SSH/Docker probes.
- `hosts` (default) validates `need_controller hosts` and `pool.conf` (exits 1 on worker or invalid `pool.conf`), prints nothing and exits 0 on an unconfigured host with no entries, and never calls `gh`.
- On a controller, derives the serve volume and home image from `serve.conf`'s `owner=` (never `gh`). If the controller cannot use the key (missing/unavailable Docker, missing `owner=`, missing volume/image/key), prints the aligned table with every configured host marked `STATUS=unprobed` and explains why on stderr, exiting 0.
- Otherwise runs one container mounting `$serve_volume:/d:ro` with `--add-host=host.docker.internal:host-gateway` that probes `local` and all `pool.conf` workers **in parallel**, each bounded by `CODEO_POOL_TIMEOUT`, using `/d/id_ed25519` and `/d/known_hosts` (`IdentitiesOnly=yes`, `BatchMode=yes`, `StrictHostKeyChecking=yes`).
- Displays a bash 3.2-safe #597-style spinner on TTY stderr while probing (`NO_COLOR=1`, `CODEO_PROGRESS=0|1`, UTF-8 rotating square vs ASCII `-\|/` using the caller's pre-`LC_ALL=C` locale, cursor hide/restore on `EXIT`/`INT`/`TERM`), stopping cleanly before writing the aligned table (`HOST`, `TARGET`, `ROLE`, `STATUS`, `DOCKER`, `CONTAINERS`, `PLATFORM`, `CODEO`) to stdout. Always exits 0 once the table is printed even when hosts are down/timeout/refused.

## CLI, Docs & Tests

- Update `templates/containers/.devcontainer/codeo` (`cmd_serve` accepts `hosts [--plain]`, `codeo serve --help`), `templates/containers/.devcontainer/codeo.1` (re-embedded & stamped), `.devcontainer/README.md`, `docs/setting-up.md`, and `changelog.d/601.md`.
- Update existing plain-output assertions in `tests/codeo-pool.test.sh` and `tests/worktree-pool.test.sh` to `--plain`, add `info` request tests in `tests/serve.test.sh`, and add comprehensive status-table tests in `tests/codeo-pool.test.sh` (healthy, down, timeout, refused, unavailable Docker, older worker fallback, key-only auth without engineer SSH, parallel timing ~1x `CODEO_POOL_TIMEOUT`, unprobed controller fallback, worker refusal, no `gh`, TTY spinner / `NO_COLOR` / `CODEO_PROGRESS=0`, and `--plain`).
- Re-embed man page, stamp & render templates, and verify `scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh` (including bash 3.2 `/bin/bash -n`), and full `codeo gate`.
