# Draft — gate-linux-pool-failover

| | |
|---|---|
| Issue | _Not yet filed_ |
| Draft | `new-gate-linux-pool-failover.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Round 2 — Q1–Q3 answered ("Go with your recommendations"). Drafted full issue with start section, labels, and priority (`priority: medium`), awaiting explicit engineer approval at the review gate before creating the issue on GitHub.

## Questions

### Q1 — Should pool failover try every remaining healthy Linux worker before falling back?

**Why it matters:** determines whether `codeo gate` (under `gate.linuxHost: "pool"`) iterates through all remaining healthy Linux workers in priority/load order on an infrastructure failure (`exit 3 / 124 / 137 / 255`) before falling back to local execution (`linuxMode: optional`) or aborting with `EX_INFRA` (`linuxMode: required`), or stops after a fixed retry limit.
**Options:** try all remaining healthy Linux workers in priority/load order (recommended) · cap at N attempts · no preference, you pick.

**Answer:**
Go with your recommendation — try all remaining healthy Linux workers in priority/load order before falling back locally (`optional`) or aborting with `EX_INFRA` (`required`).

### Q2 — Should `codeo gate` surface the worker's failure reason when failing over or falling back under `linuxMode: optional`?

**Why it matters:** today `scripts/gate.sh` prints `gate_log_tail` only under `linuxMode: required`; under `linuxMode: optional`, the engineer sees only `unavailable on spark (kbajpai@spark.lan) (exit 3) (2s)` with no clue whether a preflight tool (`shellcheck`, `jq`, `flock`, `docker`, etc.) was missing or SSH failed.
**Options:** yes, print the worker's error reason / log tail on failover and optional fallback (recommended) · keep it quiet and only log to `linux.log` · no preference, you pick.

**Answer:**
Go with your recommendation — yes, surface the worker's failure reason / `linux.log` tail on failover and `linuxMode: optional` fallback.

### Q3 — Is diagnosing/provisioning `spark` itself out of scope, and should this issue cover only Linux workers (keeping macOS hosts like `studio.lan` for `macos` suites)?

**Why it matters:** `studio.lan` is macOS and intentionally excluded by `codeo-pool.sh pick --linux-worker` (it already ran `[mac: 31/31 on studio.lan]`), while Linux workers in `pool.conf` (e.g., `ubuntu`) were never tried after `spark` exited 3. Also lets us know if you saw what `spark`'s `linux.log` printed so we can include it as a concrete reproduction note.
**Options:** Linux workers only, `spark` provisioning out of scope (recommended) · include anything else (specify).

**Answer:**
Go with your recommendation — Linux workers only, `spark` provisioning out of scope.

## Notes

### Phase 1 Root Cause Investigation (`2026-12-27`)

- **Observed output (`codeo gate run 697` from `/home/kbajpai/Source/codeo-home/`):**
  ```text
  codeo gate: PR #697 (HEAD)
    ✓ fetch & worktree main@3969ec2, PR #697@9af5619 (1s)
    ✓ trial merge      clean (0s)
  codeo gate: warning: gate.appId (6418965) is combined with local runner "host" suite(s) (containers, shellcheck, tests); local host-runner suites run as the same OS user and can read the GitHub App private key — prefer runner "container" or gate.linuxMode "required"
    ✓ qc-verdict       pass (1s)
    ✗ linux            unavailable on spark (kbajpai@spark.lan) (exit 3) (2s)
  codeo gate: linux worker (spark (kbajpai@spark.lan)) unavailable (exit 3); falling back to local execution
    ✓ containers       pass (0s)
    ✓ shellcheck       pass (1m 11s)
    ◳ tests            9/179 (0 failed) · last: cmd-mode.test.sh [mac: 31/31 on studio.lan] (5m 12s)
  ```
- **Code findings (no duplicate open issues; related closed: `#622`, `#681`):**
  1. `scripts/gate.sh` (`gate_resolve_linux_host` at L1477–1504 and `gate_run_linux_remote` at L1581–1709): when `g_linux_host == pool`, `gate.sh` calls `codeo-pool.sh pick --linux-worker --format target` once, receiving only the single top-ranked Linux worker (`spark`).
  2. When that worker exits with an infrastructure code (`3 | 124 | 137 | 255`), `gate_run_linux_remote` has no loop/failover over remaining pool workers: under `linuxMode == optional` it immediately returns `10` (local fallback), and under `linuxMode == required` it immediately exits `EX_INFRA` (`4`).
  3. Under `linuxMode == optional` (`scripts/gate.sh` L1695–1702), `gate.sh` does not print `gate_log_tail "$log"` (unlike `linuxMode == required` at L1705), hiding the `gate-linux:` error explaining why `spark` exited `3`.
  4. `.devcontainer/codeo-pool.sh` (`cmd_pick` at L1856–2058) only prints a single winning host (no ranked candidate list or exclusion option) and only checks live host reachability / `linux/*` platform / load thresholds — not repo suite preflight readiness (e.g., `shellcheck`, `jq`, `flock`, `docker`), so a reachable Linux worker that lacks a host-suite preflight can be picked first and then exit `3` in `scripts/gate-linux.sh`.
  5. `studio.lan` is macOS and was intentionally excluded from `--linux-worker` (`cmd_pick` L1924 / L1984); it ran the `macos` suite (`[mac: 31/31 on studio.lan]`).
- **Secondary effect with `gate.appId`:** falling back to local execution when another healthy Linux worker (e.g., `ubuntu`) is available in the pool needlessly runs PR `host`-runner suites on the gatekeeper machine that holds the GitHub App private key.

### Proposed Draft (Review Gate)

- **Title:** `fix(gate): fail over across remaining Linux pool workers on infra errors and surface failure reason`
- **Issue Type:** _(none — user-owned repository has no Issue Types)_
- **Labels:** `bug`, `priority: medium`
- **Priority reason:** `medium` — worth doing; there is a workaround (pinning `gate.linuxHost` / `CODEO_GATE_LINUX_HOST` to a working Linux worker or fixing the failing worker's preflight), or the effect is limited.

```markdown
### Description

When `codeo gate` runs with `gate.linuxHost: "pool"`, it selects only a single top-ranked Linux worker from `pool.conf` and dispatches all matched Linux suites to it. If that worker fails with an infrastructure exit code (`3`, `124`, `137`, or `255` — for example, a missing host-suite preflight tool, missing `flock`/`docker`, or an SSH/transport failure), `codeo gate` never tries any other healthy Linux worker in the pool:

- Under `gate.linuxMode: "optional"`, it immediately falls back to local execution on the gatekeeper host and omits the worker's error reason from `linux.log`, printing only `unavailable on <worker> (exit <rc>)`.
- Under `gate.linuxMode: "required"`, it immediately aborts with `EX_INFRA` (exit `4`) without trying remaining healthy Linux workers.

**Observed output (`codeo gate run 697` with `gate.linuxHost: "pool"` and `gate.linuxMode: "optional"`):**

```text
codeo gate: PR #697 (HEAD)
  ✓ fetch & worktree main@3969ec2, PR #697@9af5619 (1s)
  ✓ trial merge      clean (0s)
codeo gate: warning: gate.appId (6418965) is combined with local runner "host" suite(s) (containers, shellcheck, tests); local host-runner suites run as the same OS user and can read the GitHub App private key — prefer runner "container" or gate.linuxMode "required"
  ✓ qc-verdict       pass (1s)
  ✗ linux            unavailable on spark (kbajpai@spark.lan) (exit 3) (2s)
codeo gate: linux worker (spark (kbajpai@spark.lan)) unavailable (exit 3); falling back to local execution
  ✓ containers       pass (0s)
  ✓ shellcheck       pass (1m 11s)
  ◳ tests            9/179 (0 failed) · last: cmd-mode.test.sh [mac: 31/31 on studio.lan] (5m 12s)
```

Other healthy Linux workers in the pool (e.g., `ubuntu`) were never attempted before falling back to local execution. (`studio.lan` is macOS and was intentionally excluded from Linux workers; it ran the `macos` suite in parallel.)

**Expected behavior:** When `gate.linuxHost` is `"pool"` and a chosen Linux worker fails with an infrastructure error, `codeo gate` prints why that worker failed and automatically tries the remaining healthy Linux workers in priority/load order before falling back to local execution (`linuxMode: "optional"`) or aborting with `EX_INFRA` (`linuxMode: "required"`).

### Motivation / Context

A pool may contain multiple Linux workers where the least-loaded host is reachable over SSH and reports `linux/*`, yet lacks a repo-specific preflight tool (e.g., `shellcheck`, `jq`, `flock`, or `docker`) or encounters a transient SSH/infrastructure failure. Today, one misconfigured or failing top-ranked Linux worker defeats the entire pool:

- Under `linuxMode: "optional"`, PR `host`-runner suites needlessly fall back to the local gatekeeper machine — which is especially undesirable when `gate.appId` is configured and the gatekeeper holds the GitHub App private key.
- Under `linuxMode: "required"`, the gate aborts even when another healthy Linux worker in `pool.conf` could execute the suites cleanly.
- Under `linuxMode: "optional"`, hiding the worker's `linux.log` error leaves the engineer guessing why the worker exited `3`.

### Key Requirements

- **Pool failover across all remaining healthy Linux workers:** When `gate.linuxHost` is `"pool"` and a dispatched Linux worker fails with an infrastructure error (`exit 3`, `124`, `137`, or `255`, or bundle/SSH dispatch failure), `codeo gate` must try the remaining healthy Linux pool workers in priority/load order without repeating an already-failed worker.
- **No failover on PR suite failures:** A genuine PR test/build failure (non-infra exit code) must fail the PR immediately as today and must not retry on other workers.
- **Preserve fallback / fail-closed semantics after pool exhaustion:** Only after all healthy Linux workers in the pool have been exhausted on infrastructure errors should `codeo gate` fall back to local execution (under `gate.linuxMode: "optional"`) or fail closed with `EX_INFRA` / exit `4` keeping the PR label (under `gate.linuxMode: "required"`).
- **Clear failure diagnostics:** Whenever a Linux worker is skipped on an infrastructure failure — both during pool failover and when falling back to local execution under `gate.linuxMode: "optional"` — surface the concise failure reason from `linux.log` (e.g., the `gate-linux:` error line or log tail) instead of showing only the numeric exit code.
- **Parallel macOS execution intact:** Failing over between Linux pool workers must not restart or cancel an already-running parallel `macos` worker (such as `studio.lan`) until either all Linux workers are exhausted under `required` or a PR suite fails.
- **Linux workers only:** macOS pool hosts remain excluded from Linux worker selection and continue to serve `macos` suites.
- **Explicit `gate.linuxHost` unchanged:** When `gate.linuxHost` is an explicit SSH target rather than `"pool"`, behavior remains single-target (still surfacing the failure reason under `optional` fallback).

### Acceptance Criteria

- [ ] With `gate.linuxHost: "pool"` and two healthy Linux workers where the top-ranked worker exits with an infrastructure code (`3`, `124`, `137`, or `255`), `codeo gate` automatically retries on the next healthy Linux worker in priority/load order and succeeds without falling back to local execution.
- [ ] Each failed Linux worker is tried at most once per gate run; when all healthy Linux pool workers fail with infrastructure errors, `gate.linuxMode: "optional"` falls back to local execution and `gate.linuxMode: "required"` exits `4` (`EX_INFRA`) while keeping the PR label.
- [ ] When a remote Linux worker returns a genuine PR suite failure (non-infra exit code), `codeo gate` stops immediately, fails the PR, and does not retry on other pool workers.
- [ ] When a Linux worker fails with an infrastructure error under either pool failover or `gate.linuxMode: "optional"` fallback, `codeo gate` displays the worker's error reason / `linux.log` tail alongside the exit code.
- [ ] When `gate.macHost` is running in parallel during Linux pool failover, the `macos` run continues uninterrupted across Linux worker retries.
- [ ] Automated tests cover multi-worker Linux pool failover, pool exhaustion under both `optional` and `required`, non-retry on PR failure, and surfaced error diagnostics.

### Out of Scope

- Diagnosing or provisioning missing tools on `spark` itself.
- Scheduling Linux suites onto macOS hosts (e.g., `studio.lan`).
- Persisting worker health/blacklist state across separate `codeo gate` runs.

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

- `scripts/gate.sh` (`gate_resolve_linux_host` L1477–1504, `gate_run_linux_remote` L1581–1709)
- `scripts/gate-linux.sh` (infra exit `3` paths)
- `.devcontainer/codeo-pool.sh` (`cmd_pick` L1856–2058)
- Related closed issues: `#622`, `#681`
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-27 — Q1-Q3 raised
- 2026-12-27 — Q1-Q3 answered; draft prepared for review gate
