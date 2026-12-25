# Issue — issue

## Problem Statement

Today, `codeo`'s host pool distributes issue workspaces blindly (round-robin across `local`, `spark`, and `studio` in `home-launch.sh`, and `local`-first in `codeo-pool.sh pick`), and `codeo gate` always runs Linux test suites locally on the controller. When the controller is a slower machine (such as a 4-core i7-4770) alongside much faster workers (Mac Studio M5 Max, DGX Spark, and a planned i9-10900K desktop), issue work and 20-minute test runs still land on the slow controller even when fast workers are idle. We want `codeo` to prefer faster pool workers for issue work and tests, keeping the Linux controller reserved as a lightweight control plane that only takes issue workloads when faster workers are unreachable or heavily loaded.

## Questions

1. **Scope — issue scheduling only, or also `codeo gate` Linux test offloading?**
   - **(a) Both in one issue (recommended if tightly related) or split into two?** Specifically: (1) priority/load-aware pool scheduling for issue workspaces (`codeo go`, `codeo issue`, `home-launch.sh`, `codeo-pool.sh`), and (2) letting `codeo gate` run Linux `host`/`container` suites on a configured fast Linux worker (e.g., `spark` or the i9-10900K, similar to `gate.macHost`) instead of the slow controller.
   - **Answer:** *(open)*

2. **How should "heavily loaded" and worker preference work for falling back to the controller (`local`)?**
   - **(a) Host priority/role tier + live load/container check (recommended):** Workers (with optional priority/weight or `fallback` flag, defaulting controller `local` to fallback when workers exist, or configurable via `codeo serve`) are chosen by live container count / CPU load first; `local` is used only when every matching worker is down or at/above its load/container limit.
   - **(b) Static controller-last + fixed container cap:** Always pick the least-busy worker, and spill to `local` only once every worker already has at least `N` running issue containers (ignoring CPU load average).
   - **Answer:** *(open)*

3. **What should be in scope for enrolling the i9-10900K desktop?**
   - **(a) Codeo feature + docs/verification checklist (recommended):** This issue delivers the codeo pool-scheduling (and gate-offload, if chosen in Q1) feature plus docs for controller-only/fallback pool topologies and Linux/WSL2 worker setup; you enroll the i9-10900K (`codeo serve add ...`) once ready.
   - **(b) Also include a helper/doc guide specifically covering dual-boot / intermittent workers** (e.g., gracefully skipping a worker that is booted into Windows or offline without slowing down `codeo go` / `codeo serve hosts`).
   - **Answer:** *(open)*
