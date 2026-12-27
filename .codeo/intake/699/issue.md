# Issue #699 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/699 |
| Draft | `new-gate-linux-pool-failover.kbajpai` |
| Updated | 2026-12-27 |

## Where this stands

Filed as https://github.com/kbajpai/codeo/issues/699 with labels `bug`, `priority: medium`.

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

## Outcome

- Filed GitHub issue `#699` (`https://github.com/kbajpai/codeo/issues/699`): `fix(gate): fail over across remaining Linux pool workers on infra errors and surface failure reason`.
- Labels: `bug`, `priority: medium`.
- Start section added and filled with `#699`.

## Log

- 2026-12-27 — Q1-Q3 raised
- 2026-12-27 — Q1-Q3 answered; draft prepared for review gate
- 2026-12-27 — Approved and filed as #699
