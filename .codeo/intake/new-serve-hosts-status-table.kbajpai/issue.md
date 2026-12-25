# Issue draft — issue

| | |
|---|---|
| Issue | not filed yet |
| Branch | none |
| Updated | 2026-12-25 |

## Where this stands

**Problem as understood.** `codeo serve hosts` prints only what `serve.conf` and `pool.conf` say, one
`<name> <user>@<address>:<port>` line per host. It does not show whether a host answers, whether its Docker
works, how many containers it holds, or which platform and codeo version it runs. The operator has to piece
that together from `codeo serve check`, `codeo ls` and manual SSH. The request is a status table with one row
per host that stays useful when a host is down or runs an older codeo.

No duplicate found. #383 (closed) made `codeo ls` pool-aware; #594 (open) adds capability tags; #597 (open)
sets the progress style. Q1-Q5 are open; the issue is drafted once they are answered.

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

### Q2 — Is the table the default output?

**Why it matters:** the request leaves this to `/codeo:plan`, but it decides the acceptance criteria. In the
repository only tests read the current lines; scripts of your own might too.
**Options:** (a) the table is the default, and `--plain` prints today's lines without probing (recommended) ·
(b) today's lines stay the default, and `--status` prints the table · (c) leave it to `/codeo:plan`.

**Answer:**

### Q3 — Which containers does CONTAINERS count?

**Why it matters:** `codeo ls` shows only your own containers for the current project. A pool host can serve
several projects.
**Options:** (a) your codeo containers on that host, across all projects (recommended) · (b) yours, current
project only, matching `codeo ls` · (c) every container on the host, codeo or not, as a measure of load.

**Answer:**

### Q4 — What is the exit status when a worker is down?

**Why it matters:** the command exits 0 today because it never contacts a host. `codeo ls` exits 1 when a
worker does not answer.
**Options:** (a) 0: the table was printed and the row says the host is down (recommended) · (b) 1, matching
`codeo ls`, so a script can use it as a health check.

**Answer:**

### Q5 — Who adds the TAGS column, this issue or #594?

**Why it matters:** `pool.conf` has no tags today, and a line with a fifth field stops the command with an error.
The tag format is defined by #594, whose criteria already say `codeo serve hosts` displays capabilities.
**Options:** (a) #594 adds the column to this table; it is out of scope here (recommended) · (b) this issue adds
the column and waits for #594 to merge first.

**Answer:**

## Notes

- Left for `/codeo:plan`: extend `ping` or add a read-only request for the extra fields. `home-launch.sh` passes
  the `ping` answer through, and the README says the key accepts three requests and nothing else, so either
  choice also touches the documented limits of that key.
- Kept from the request: hosts probed in parallel within `CODEO_POOL_TIMEOUT`, no `gh` call, refused on a worker,
  bash 3.2. An unconfigured host prints nothing today and is not refused; that stays.
- `issue.priority` is on, so a priority is proposed with the draft. The repository has no Issue Types.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-25 — Q1-Q5 raised · cost: codeo 1.7.0 · 1m · opus-5-6 169k in + 520k cached / 5k out
