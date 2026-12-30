# Issue (new) — issue

## Questions

### Q1 — Does a plain `codeo update` on the controller update the workers?

**Why it matters:** it changes what an existing command does on every controller. **Options:** (a) yes, by default · (b) only with a new flag, such as `--all`. **Suggested:** (a), as the request reads; `--host local` (Q2) is then the way to update only this machine.

**Answer:**

### Q2 — What does `--host <name>` update?

**Why it matters:** it decides whether the controller changes too. **Options:** (a) only the named host, with `local` meaning this machine · (b) the named host and the controller. **Suggested:** (a), matching how `codeo go --host` names one target.

**Answer:**

### Q3 — Which version do the workers get?

**Why it matters:** a worker can be ahead of the controller, or a release can land mid-run. **Options:** (a) the release the controller is updated to, or the one `--version` names, even if that moves a worker back · (b) each worker takes the latest release itself. **Suggested:** (a), so the pool ends on one version.

**Answer:**

### Q4 — What happens when a worker is unreachable or its update fails?

**Why it matters:** it sets the exit status scripts see. **Options:** (a) carry on with the others, keep the controller's update, name each failed worker and exit non-zero · (b) the same, but only a warning and exit 0. **Suggested:** (a).

**Answer:**

## Notes

Request (engineer's words): "Can enhance the codeo update command so that when it is run on controller, all workers also get update with one command? Or if host paramter is provided that that host is updated?"

- Today `codeo update` acts on one machine. On a controller, `upd_drift_summary` (`.devcontainer/codeo`) reads each worker's version over the engineer's own SSH login and prints "pool worker(s) behind ...; run codeo update on each".
- `codeo update` has no `--host` option.
- No duplicate found. #406 (closed) put updating remote workers out of scope as a possible follow-up.
- Assumed unless the engineer objects: `--check` covers the workers and stays read-only; `-q` and `--cli-only` apply to them too; running it on a worker updates only that worker.

## Outcome

_Pending — written at the hand-off._
