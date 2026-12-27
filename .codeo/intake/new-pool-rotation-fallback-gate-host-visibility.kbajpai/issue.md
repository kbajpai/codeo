# Issue #new — issue

| | |
|---|---|
| Draft | `pool-rotation-fallback-gate-host-visibility` |
| Updated | 2026-12-27 |

## Where this stands

Initial codebase exploration complete against `main` (`88e55c49`). Q1–Q3 raised for the engineer to confirm scope before drafting the issue body.

## Problem statement

Although #622, #684, and #699 already implemented priority/load-aware worker selection with `local` fallback (`home-launch.sh`, `codeo-pool.sh`) and remote Linux pool offloading with failover (`scripts/gate.sh`), three gaps remain when operating from a less powerful controller:

1. `codeo go` captures `home-launch.sh` / `codeo issue` output and drops the `spilling over to local (...)` notice on non-`--verbose` runs, so fallback to the controller prints only `host: local` with no reason.
2. `codeo-pool.sh pick` (used by `codeo gate` when `gate.linuxHost=pool` and by `codeo issue`) has no round-robin tie-breaker cursor, so equally loaded/idle workers always select the first worker in `pool.conf` instead of rotating.
3. From the controller, there is no live visibility into which host is running `codeo gate` tests: `gate.run` records only `phase` (not the active Linux/macOS host or controller fallback reason), `codeo gate status` omits execution hosts, and the live progress line drops `on <host>` once Linux `[done/total]` test counts appear.

## Questions

### Q1 — Scope: include all three gaps in one issue?

1. Surface the controller spillover reason on `codeo go` (without requiring `--verbose`).
2. Add round-robin tie-breaking rotation to `codeo-pool.sh pick` (affecting `codeo gate` with `linuxHost=pool` and `codeo issue`) so equally loaded workers rotate instead of always picking the first entry in `pool.conf`.
3. Record and display the active test host(s) (Linux worker or `local` fallback + reason, and macOS host) from the controller.

- **(a) All three in one issue (recommended)** — tightly coupled follow-ups to #622.
- **(b) Split** — separate `codeo go` / pool pick rotation from `codeo gate` host visibility.

**Answer:**

### Q2 — `codeo gate` controller fallback policy

Today, `gate.linuxMode=optional` already falls back to the controller when all Linux pool workers are unavailable, while `gate.linuxMode=required` (currently set in your user config) fails closed with exit 4.

- **(a) Keep `linuxMode` semantics as-is (`optional` = fallback, `required` = fail closed) and improve fallback reporting (recommended):** you can switch your controller to `codeo gate config set linuxMode optional` immediately, while this issue adds clear fallback reporting in `codeo gate status`, live progress, and output.
- **(b) Also change the default or add a fallback-with-warning behavior under `pool`.**

**Answer:**

### Q3 — Where should active test execution hosts be shown?

- **(a) All three surfaces (recommended):** `codeo gate status` (while busy, showing Linux worker/local+fallback reason and macOS host), the live `codeo gate` progress line (preserving `on <host>` alongside `[done/total]` counts), and the PR proof comment.
- **(b) Controller CLI only:** `codeo gate status` and live `codeo gate` progress only (leave PR proof comment unchanged).

**Answer:**

## Notes

- Checked live controller state on `main` (`88e55c49`): `pool.conf` already has `local` as `role=fallback` plus workers `spark`, `studio`, `ubuntu`; `codeo gate settings` has `linuxHost=pool (user)` and `linuxMode=required (user)`.
- Duplicate search confirmed no existing open issue covers these three gaps (#622, #684, #699 are closed; #701 and #704 are separate container-runner issues).

## Outcome

_Pending — waiting on Q1–Q3 answers._

## Log

- 2026-12-27 — Q1–Q3 raised after checking main (88e55c49) and live controller pool/gate config · cost: unavailable · time: unavailable
