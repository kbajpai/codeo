# Issue — init in the home container launches the issue container

| | |
|---|---|
| Updated | 2026-12-01 |

## Where this stands

Round 1. Request: when `/codeo:init #<N>` runs in the home container, it should also create and start the issue's container (what `codeo issue <N> <branch>` does on the host), if that is possible. Today init only prints the commands to run on the host. Found: the home container has no container engine and no socket on purpose (`.devcontainer/README.md:399`; rule cleanup-03 "never mount or ask for the container engine's socket"); `codeo go <N>` on the host already does init + container in one step.

## Questions

### Q1 — Keep "no engine in the home container", or relax it?
**Why it matters:** keeping it means the container has to be started by something on the host acting on a request from the home container; relaxing it (mounting the Docker socket) is simpler but gives the home container root-equivalent control of the host and reverses a deliberate rule.
**Options:** keep it — a host-side helper does the launch · relax it — mount the socket, opt-in · no preference, you pick.

**Answer:**

### Q2 — What makes `codeo go <N>` on the host not enough?
**Why it matters:** if the friction is switching to a host terminal at all, the requirement is "never leave the home container's session"; if it is something else (go's headless init, no chat), the issue is different.

**Answer:**

### Q3 — Container only, or sandbox too; and start only, or also open it?
**Why it matters:** sets the scope and the acceptance criteria.
**Options:** container only, started and ready for `codeo shell <N>` · also sandbox · also open a shell/VS Code window.

**Answer:**

## Outcome

_Pending — written at the review gate._
