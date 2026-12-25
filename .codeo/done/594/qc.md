# QC Report: #594

## Outcome

### Round 1 — verdict: CLEAR

- **Graded HEAD:** `a8a248b6`
- **Build & lint:** `bash tools/shellcheck.sh` passed; `bash scripts/containers.sh --check` passed (22/22 managed files `ok`).
- **Tests:** 25/25 affected suites passed (`worktree-pool`, `codeo-pool`, `serve`, `serve-multiproject`, `home-launch`, `codeo-command*`, `containers`, `readme`, `cmd-mode`, `gnu-free`, `pipefail-safe`, `doctor*`, `track*`, `review-docs`, `ci-workflow`).
- **Independent review:** Adversarial QC subagent identified 6 blocking findings (CI stub list, worktree symlink safety, cross-repo ownership gate, Docker-less `cmd_holds` and `codeo ls`, all-down filtered `home-launch.sh` exit code) plus 1 follow-up regression in multi-project `cmd_holds`; all were fixed, tested, and verified **CLEAR**.
- **Non-blocking findings:**
  - Primary-project `codeo-worktree.sh` provisioning in `install.sh`/`codeo update`/`tools/release.sh` (optional follow-up).
  - `codeo-pool.sh pick` skipping unreachable hosts when multiple hosts match (optional follow-up).
  - Single-host `client.conf` `capabilities=` propagation (optional follow-up).
