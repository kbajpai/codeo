# Issue #594 — Phase 4: Add pool host capability tags and OS-neutral native git-worktree issue workspaces for macOS/iOS

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/594 |
| State | OPEN |
| Labels | `enhancement`, `priority: high` |
| Captured | 2026-12-24 |

## Description

Add host capability tags to `pool.conf` (such as `macos,xcode` vs `linux,docker,kvm`) and implement OS-neutral native git-worktree issue workspaces (`--runtime worktree`) with full codeo lifecycle parity, enabling native iOS (Xcode/Simulators) development on macOS pool workers like `studio.lan` alongside Linux Docker containers.

## Acceptance Criteria

- [ ] `pool.conf` accepts optional capability tags per host while remaining backward compatible with untagged entries, and `codeo serve hosts` displays each host's capabilities.
- [ ] Pool selection routes issue starts only to workers whose capability tags satisfy the project's/flag's requirements (e.g., `macos,xcode` routes to `studio.lan` and skips Linux-only workers) and reports a clear error if no matching host is reachable.
- [ ] `codeo issue <N> --runtime worktree` (and `codeo go <N>` when configured or flagged for `worktree`) creates an isolated git worktree on the target host (macOS or Linux), checks out the issue branch, writes `.codeo/active`, passes `role.sh` as `issue:<N>`, and records an active row on the issue's tracking comment.
- [ ] `codeo shell <N>`, `codeo open <N>`, `codeo ls`, `codeo rm <N>`, and `codeo done <N>` find and operate on native worktree workspaces across local and remote pool hosts with the same ownership checks, `--override`, and safe-removal proofs as containers.
- [ ] Removing a worktree workspace (`codeo rm <N>` / `codeo done <N>`) cleanly runs `git worktree remove`, prunes metadata, leaves other issues' worktrees intact, and marks the tracking row removed.
- [ ] Worktree workspace lifecycle and capability routing are covered by automated tests on both Linux and macOS (`gnu-free` / BSD-safe).
