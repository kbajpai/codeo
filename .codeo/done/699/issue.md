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

- Observed in `codeo gate run 697` with `gate.linuxHost: "pool"` and `gate.linuxMode: "optional"`: `spark (kbajpai@spark.lan)` exited `3` in `2s`, and `codeo gate` immediately fell back to local execution without trying other healthy Linux workers in the pool (`ubuntu`, etc.) and without showing the error reason from `linux.log`.

## Outcome

- Filed GitHub issue `#699` (`https://github.com/kbajpai/codeo/issues/699`): `fix(gate): fail over across remaining Linux pool workers on infra errors and surface failure reason`.
- Labels: `bug`, `priority: medium`.

## Log

- 2026-12-27 — Approved and filed as #699 · cost: unavailable
