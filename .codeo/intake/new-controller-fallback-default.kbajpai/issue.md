# Issue (draft) — issue

| | |
|---|---|
| Draft | `new-controller-fallback-default.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Q1-Q2 answered. Draft presented for approval; not filed.

## Questions

### Q1 — Should `codeo issue` follow `codeo-pool.sh`'s implicit fallback default, or should `codeo serve add` write `controller_role=fallback`?

**Why it matters:** Decides whether existing controllers with workers in `pool.conf` (and no `controller_role` in `serve.conf`) immediately dispatch `codeo issue <N>` to workers unless `controller_role=active` or `--host local` is set — which supersedes the legacy `#405` local-start note tested in `tests/codeo-command.test.sh:2606` — versus keeping `codeo issue` local unless `serve.conf` explicitly sets `controller_role=fallback` (and having `codeo serve add` write it on enroll).
**Options:** make `codeo issue` default to pool fallback whenever workers exist (unless `controller_role=active` or `--host local`) · keep explicit opt-in in `codeo issue` and have `codeo serve add` write `controller_role=fallback` · both.

**Answer:** A: `codeo issue` follows the pool's default (engineer: "go with your picks", 2026-12-27).

### Q2 — Should this issue stay strictly about `codeo issue` controller-fallback routing, or also add a `/codeo:doctor` hint when a local gatekeeper has Linux pool workers while `gate.linuxMode` is `off`?

**Why it matters:** Sets scope and acceptance criteria — whether `scripts/doctor.sh` is part of this issue or explicitly out of scope for a separate follow-up.
**Options:** `codeo issue` fallback routing only · include a `/codeo:doctor` hint for `gate.linuxMode=off` on a controller with Linux workers.

**Answer:** Routing only, no doctor hint (engineer: "go with your picks", 2026-12-27).

## Notes

### Phase 1 observations
- `.devcontainer/codeo-pool.sh` (`effective_priority` lines 479–492, `tier_label` lines 495–502): when `pool.conf` has workers (`has_workers == 1`) and `serve.conf` leaves `controller_role` and `priority` unset, `local` gets effective priority `100` and `codeo serve hosts` displays `TIER: fallback`.
- `.devcontainer/codeo` (`cmd_issue` lines 3976–4021): initializes `ctrl_fallback=0` and only sets `ctrl_fallback=1` when `serve.conf` explicitly contains `controller_role=fallback` or `priority > 10`. Otherwise `codeo issue <N> <branch>` starts the container locally on the controller and prints `codeo: note: starting on this machine; codeo go <N> or /codeo:init starts it on a pool host`.
- Observed in live pool on `linux.lan` (`serve.conf` without `controller_role`, `pool.conf` with `spark`, `studio`, `ubuntu`): `codeo serve hosts` showed `local` as `fallback`, yet `#665` started on `linux.lan` and newer issues needed `--host` until `codeo serve set local --fallback` was run manually.
- Existing test `tests/codeo-command.test.sh:2606` (from `#405`, prior to `#622`) asserts the legacy local-start note when `pool.conf` exists without `controller_role=fallback`; `tests/pool-scheduling.test.sh:301` only tests auto-dispatch after writing `controller_role=fallback` to `serve.conf`.

### Draft for approval

Title: fix(serve): codeo issue ignores the pool's implicit fallback default for the controller
Labels: bug, priority: medium

````markdown
### Description

On a controller with workers in `pool.conf` and no `controller_role` in `serve.conf`, the pool treats the controller as a fallback host, but `codeo issue <N>` starts the issue on the controller anyway. The two read the default differently:

- `.devcontainer/codeo-pool.sh` (`effective_priority`) gives `local` priority 100, tier `fallback`, whenever the pool has workers.
- `.devcontainer/codeo` (`cmd_issue`) goes to the pool only when `serve.conf` has `controller_role=fallback` or a priority above 10.

So `codeo serve hosts` shows the controller as a fallback while new issues still start on it.

### Motivation / Context

Seen on a controller with three workers: issues started locally, and needed `--host` until `codeo serve set local --fallback` was run by hand.

### Key Requirements

- `codeo issue` uses the same controller-role default as the pool: with workers and nothing set, the controller is a fallback.
- `controller_role=active` or a priority of 10 or less keeps new issues on the controller, and so does `--host local`.
- A controller with no workers behaves as it does now.
- Existing pools change behaviour without any config edit, so the docs and the change note say so and name how to opt out.

### Acceptance Criteria
- [ ] With workers and no `controller_role` or priority, `codeo issue <N>` dispatches to a worker.
- [ ] With `controller_role=active`, or with `--host local`, it starts on the controller.
- [ ] With no workers, it starts on the controller.
- [ ] `codeo serve hosts` and `codeo issue` agree on the controller's role in each case above.
- [ ] Tests cover these cases, replacing the one that expects a local start by default, and the docs describe the default.

### Out of Scope

- A `/codeo:doctor` hint about Linux workers with `gate.linuxMode` off.
- Changing how auto-dispatch ranks workers.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `.devcontainer/codeo-pool.sh` `effective_priority`, `tier_label`
- `.devcontainer/codeo` `cmd_issue`
- `tests/codeo-command.test.sh` around line 2606, `tests/pool-scheduling.test.sh` around line 301
````

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-26 — Q1-Q2 raised · cost: codeo 1.12.0 · 1m · gemini-4-neon-high 40k in + 888k cached / 6k out
