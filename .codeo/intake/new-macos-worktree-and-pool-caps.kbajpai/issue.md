# Issue #draft — issue

| | |
|---|---|
| Draft | `new-macos-worktree-and-pool-caps.kbajpai` |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 4 (pool host capability tags and native macOS worktree workspaces for iOS). Waiting on engineer answers to Q1–Q3 before drafting the issue body.

## Questions

### Q1 — How should pool host capability routing work between Linux and macOS workers?

**Why it matters:** `pool.conf` currently treats all hosts as interchangeable Docker hosts (`<name> <user> <address> <port>`). With Linux (`spark.lan`, local) and macOS (`studio.lan`), iOS issues must route to a `macos,xcode` host while Linux Docker/KVM issues should stay on `linux,docker` hosts.
**Options:**
- (a) (Recommended) Add optional capability tags to `pool.conf` entries (e.g., `macos,xcode` vs `linux,docker,kvm`), let `.codeo/config.json` declare default runtime (`container` or `worktree`) and required capabilities (overridable per run with `--runtime` / `--host`), and filter eligible pool hosts accordingly.
- (b) Route only by explicit `--host <name>` flag without capability tags in `pool.conf`.

**Answer:**

### Q2 — What lifecycle parity should native worktree workspaces have with issue containers?

**Why it matters:** Determines whether `codeo shell`, `codeo ls`, `codeo rm`, `codeo done`, `codeo go`, and issue tracking comments treat a native macOS worktree as a first-class issue workspace.
**Options:**
- (a) (Recommended) Full lifecycle parity — `codeo issue <N> --runtime worktree` creates an isolated git worktree on the target host (under a dedicated worktree root, off a shared repo mirror), writes `.codeo/active`, passes `role.sh` (`issue:<N>`), supports `codeo shell <N>` (SSH into that worktree), `codeo open <N>` (VS Code / Remote-SSH hint), `codeo ls`, `codeo rm <N>`, `codeo done <N>`, and issue tracking comments.
- (b) Minimal MVP — only `codeo issue <N> --runtime worktree`, `codeo shell <N>`, and `codeo rm <N>` (skip `codeo go` and tracking comment rows for worktrees).

**Answer:**

### Q3 — Should native worktree workspaces work on both macOS and Linux hosts, or macOS only?

**Why it matters:** Native git worktrees are standard git + bash 4.3+, so keeping the implementation OS-neutral lets Linux hosts also use `--runtime worktree` when desired and makes automated testing on Linux straightforward.
**Options:**
- (a) (Recommended) Keep the worktree workspace implementation OS-neutral (works on both macOS and Linux hosts), while `pool.conf` capability tags (`macos,xcode`) handle routing iOS workloads specifically to Mac hosts.
- (b) Restrict `--runtime worktree` to macOS hosts only.

**Answer:**

## Notes

- Phase 4 of 4 to enable first-class native iOS (Xcode/Simulators) development on `studio.lan` within `codeo`'s workflow and pool model.
- Related code: `templates/containers/.devcontainer/codeo-pool.sh`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/scripts/role.sh`.

## Outcome

_Pending — written at filing._

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
