# Issue (draft) — issue

| | |
|---|---|
| Draft | `new-controller-fallback-default.kbajpai` |
| Updated | 2026-12-26 |

## Where this stands

Phase 1 investigation confirmed the mismatch between `codeo-pool.sh` (which defaults `local` to tier `fallback` / priority `100` whenever `pool.conf` has workers) and `.devcontainer/codeo`'s `codeo issue` path (which only sets `ctrl_fallback=1` when `serve.conf` explicitly holds `controller_role=fallback` or `priority > 10`). Waiting on Q1–Q2 before drafting the issue body for review.

## Questions

### Q1 — Should `codeo issue` follow `codeo-pool.sh`'s implicit fallback default, or should `codeo serve add` write `controller_role=fallback`?

**Why it matters:** Decides whether existing controllers with workers in `pool.conf` (and no `controller_role` in `serve.conf`) immediately dispatch `codeo issue <N>` to workers unless `controller_role=active` or `--host local` is set — which supersedes the legacy `#405` local-start note tested in `tests/codeo-command.test.sh:2606` — versus keeping `codeo issue` local unless `serve.conf` explicitly sets `controller_role=fallback` (and having `codeo serve add` write it on enroll).
**Options:** make `codeo issue` default to pool fallback whenever workers exist (unless `controller_role=active` or `--host local`) · keep explicit opt-in in `codeo issue` and have `codeo serve add` write `controller_role=fallback` · both.

**Answer:**

### Q2 — Should this issue stay strictly about `codeo issue` controller-fallback routing, or also add a `/codeo:doctor` hint when a local gatekeeper has Linux pool workers while `gate.linuxMode` is `off`?

**Why it matters:** Sets scope and acceptance criteria — whether `scripts/doctor.sh` is part of this issue or explicitly out of scope for a separate follow-up.
**Options:** `codeo issue` fallback routing only · include a `/codeo:doctor` hint for `gate.linuxMode=off` on a controller with Linux workers.

**Answer:**

## Notes

### Phase 1 observations
- `.devcontainer/codeo-pool.sh` (`effective_priority` lines 479–492, `tier_label` lines 495–502): when `pool.conf` has workers (`has_workers == 1`) and `serve.conf` leaves `controller_role` and `priority` unset, `local` gets effective priority `100` and `codeo serve hosts` displays `TIER: fallback`.
- `.devcontainer/codeo` (`cmd_issue` lines 3976–4021): initializes `ctrl_fallback=0` and only sets `ctrl_fallback=1` when `serve.conf` explicitly contains `controller_role=fallback` or `priority > 10`. Otherwise `codeo issue <N> <branch>` starts the container locally on the controller and prints `codeo: note: starting on this machine; codeo go <N> or /codeo:init starts it on a pool host`.
- Observed in live pool on `linux.lan` (`serve.conf` without `controller_role`, `pool.conf` with `spark`, `studio`, `ubuntu`): `codeo serve hosts` showed `local` as `fallback`, yet `#665` started on `linux.lan` and newer issues needed `--host` until `codeo serve set local --fallback` was run manually.
- Existing test `tests/codeo-command.test.sh:2606` (from `#405`, prior to `#622`) asserts the legacy local-start note when `pool.conf` exists without `controller_role=fallback`; `tests/pool-scheduling.test.sh:301` only tests auto-dispatch after writing `controller_role=fallback` to `serve.conf`.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-26 — Q1-Q2 raised · cost: codeo 1.12.0 · 1m · gemini-4-neon-high 40k in + 888k cached / 6k out
