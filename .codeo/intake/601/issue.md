# Issue #601 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/601 |
| Branch | none |
| Updated | 2026-12-25 |

## Where this stands

Q1-Q5 answered. The draft is at the review gate. Filed as #601.

## Questions

### Q1 — Which SSH route should the probe use?

**Why it matters:** the request asks for the `codeo-serve` key "like `codeo ls`", but `codeo ls` does not use it.
It logs in to each worker with your own SSH login, one worker after another. Only `home-launch.sh`, inside the
home container, uses the `codeo-serve` key. That key exists only on a Docker volume, so the host command would
have to probe through a container on the controller. The key also accepts only `ping`, `status <N>` and
`start`; there is no `list`. So an older worker could show `up`, with `-` for everything else.
**Options:** (a) the `codeo-serve` key, as requested: it tests the route that starts containers and needs no
login of yours, but it needs the controller's Docker and home image, and when those are missing the table says
the workers could not be probed (recommended) · (b) your own SSH login, as `codeo ls` does: simpler, but a
worker without passwordless login looks down.

**Answer:**
(a) the `codeo-serve` key.

### Q2 — Is the table the default output?

**Why it matters:** the request leaves this to `/codeo:plan`, but it decides the acceptance criteria. In the
repository only tests read the current lines; scripts of your own might too.
**Options:** (a) the table is the default, and `--plain` prints today's lines without probing (recommended) ·
(b) today's lines stay the default, and `--status` prints the table · (c) leave it to `/codeo:plan`.

**Answer:**
(a) the table is the default; `--plain` prints today's lines.

### Q3 — Which containers does CONTAINERS count?

**Why it matters:** `codeo ls` shows only your own containers for the current project. A pool host can serve
several projects.
**Options:** (a) your codeo containers on that host, across all projects (recommended) · (b) yours, current
project only, matching `codeo ls` · (c) every container on the host, codeo or not, as a measure of load.

**Answer:**
(a) the caller's codeo containers across all projects.

### Q4 — What is the exit status when a worker is down?

**Why it matters:** the command exits 0 today because it never contacts a host. `codeo ls` exits 1 when a
worker does not answer.
**Options:** (a) 0: the table was printed and the row says the host is down (recommended) · (b) 1, matching
`codeo ls`, so a script can use it as a health check.

**Answer:**
(a) exit 0.

### Q5 — Who adds the TAGS column, this issue or #594?

**Why it matters:** `pool.conf` has no tags today, and a line with a fifth field stops the command with an error.
The tag format is defined by #594, whose criteria already say `codeo serve hosts` displays capabilities.
**Options:** (a) #594 adds the column to this table; it is out of scope here (recommended) · (b) this issue adds
the column and waits for #594 to merge first.

**Answer:**
(a) #594 adds the column.

## Notes

- Left for `/codeo:plan`: extend `ping` or add a read-only request for the extra fields. `home-launch.sh` passes
  the `ping` answer through, and the README says the key accepts three requests and nothing else, so either
  choice also touches the documented limits of that key.
- Kept from the request: hosts probed in parallel within `CODEO_POOL_TIMEOUT`, no `gh` call, refused on a worker,
  bash 3.2. An unconfigured host prints nothing today and is not refused; that stays.
- `issue.priority` is on, so a priority is proposed with the draft. The repository has no Issue Types.

### Draft (label enhancement, priority: medium)

    ### Description
    
    `codeo serve hosts` prints only what `serve.conf` and `pool.conf` say: one `<name> <user>@<address>:<port>` line per host, `local` first. It does not show whether a host answers, whether its Docker works, how many containers it holds, or which platform and codeo version it runs.
    
    ### Motivation / Context
    
    To learn the state of the pool, the operator has to piece it together from `codeo serve check`, `codeo ls` and manual SSH checks.
    
    ### Key Requirements
    
    - On a controller, `codeo serve hosts` prints by default an aligned table in the style of `codeo ls`, one row per host: `HOST`, `TARGET`, `ROLE` (`controller` or `worker`), `STATUS` (for example `up`, `down`, `timeout`, `refused`), `DOCKER`, `CONTAINERS`, `PLATFORM` (for example `linux/amd64`, `macos/arm64`) and `CODEO` (version).
    - `codeo serve hosts --plain` prints today's lines and probes nothing.
    - Hosts are probed with the `codeo-serve` key and its forced command, not the engineer's own SSH login, so the table tests the route that starts containers. That key lives on a Docker volume on the controller. When the controller cannot use it (no Docker, image or volume), the table still lists every configured host and says they could not be probed, and why.
    - Hosts are probed in parallel, each bounded by `CODEO_POOL_TIMEOUT`, so a sleeping host does not delay the others in turn.
    - `CONTAINERS` counts the caller's codeo containers on the host across all projects, split by state (for example `2 running, 1 stopped`).
    - An older worker still gets a row. It answers `ping` but the key has no listing request, so values it cannot supply show as `-` or `unknown`.
    - Anything added to what the key accepts is read-only, and the documented limits of the key are updated to match.
    - The exit status is 0 when the table is printed, even with hosts down. A bad `pool.conf` still fails as today.
    - On a terminal, a spinner on stderr shows while probing, in the style of #597. Non-terminal stderr, `NO_COLOR` and `CODEO_PROGRESS=0` behave as #597 describes. stdout carries only the table or the plain lines.
    - The command stays refused on a worker, prints nothing on an unconfigured host as today, never calls `gh` and never changes the pool.
    - `codeo-pool.sh` and `codeo-serve.sh` stay bash 3.2-compatible.
    
    ### Acceptance Criteria
    
    - [ ] On a controller, `codeo serve hosts` prints the aligned table with the columns above, with `local` first.
    - [ ] `codeo serve hosts --plain` prints the same lines as `codeo serve hosts` does today, with no SSH or Docker probe.
    - [ ] An unreachable, timed-out or refusing worker is reported in its own row, the other rows are complete and the exit status is 0.
    - [ ] A worker whose Docker is unavailable shows that in `DOCKER`.
    - [ ] A worker running an older codeo shows `up`, with `-` or `unknown` for what it cannot report.
    - [ ] A worker without passwordless login for the engineer, but accepting the `codeo-serve` key, shows `up`.
    - [ ] With several hosts not answering, the command finishes in about one `CODEO_POOL_TIMEOUT`, not one per host.
    - [ ] When the controller cannot use the key, every configured host is still listed with the reason.
    - [ ] `codeo serve hosts` refuses to run on a worker and never calls `gh`.
    - [ ] `codeo serve --help`, the `codeo.1` man page (re-embedded and re-stamped), `.devcontainer/README.md` and `docs/setting-up.md` are updated.
    - [ ] Tests cover healthy, unreachable and timed-out hosts, unavailable Docker, older workers and `--plain` output.
    - [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.
    
    ### Out of Scope
    
    - A `TAGS` column, host capability routing and native worktree workspaces (#594).
    - Changing the pool configuration, or running on workers.
    - Changing how `codeo ls` reaches workers.
    
    Open for `/codeo:plan`: whether the extra values come from a longer `ping` answer or a new read-only request, without breaking older workers or the callers that read `ping` today.
    
    ### Reference
    
    - `templates/containers/.devcontainer/codeo-pool.sh` (`cmd_hosts`, `cmd_list`), `templates/containers/.devcontainer/codeo-serve.sh` (`request`), `.devcontainer/scripts/home-launch.sh` (probing with the key), `templates/containers/.devcontainer/codeo` (`cmd_serve`, `cmd_list`)
    - `tests/codeo-pool.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/manpage.test.sh`, `tests/serve-live.sh`
    - Related: #383, #594, #597

## Outcome

Filed as #601 with labels enhancement and priority: medium, approved by the engineer.

## Log

- 2026-12-25 — Q1-Q5 raised · cost: codeo 1.7.0 · 1m · opus-5-6 169k in + 520k cached / 5k out
- 2026-12-25 — Q1-Q5 answered, draft presented
- 2026-12-25 — filed as #601
