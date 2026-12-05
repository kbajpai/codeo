# Issue #267 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/267 |
| Branch | `feat/267-host-service-that-starts-issue` |
| Updated | 2026-12-04 |

## Where this stands

Round 1, finished. Q1-Q4 are answered, the plan is approved and written at `docs/plans/2026-12-04-host-launch-service-267.md` (unstaged for the engineer to commit). Next: `/codeo:implement`.

## Questions

### Q1 — How does the home container reach the host, and what proves the caller is the home container?

**Why it matters:** it decides what the "service" is, what gets installed on the host, and how much of it #268 (a pool of hosts, some of them other machines, macOS and WSL2) can reuse. #268 says it "reuses #267's protocol and authentication", so a choice that only works on one machine is rebuilt there. In every option the request is the same two fixed lines, `start <N> <branch>` and `status <N>`, and the host side is one script that validates them (number, branch name, the branch on origin holding `.codeo/<N>/init.md`, no extra words) and then runs only `codeo-container.sh issue <N> <branch>`. The options differ in how the line travels and who may send it.

**Options:**
- *A — SSH with a forced command* (recommended): no new daemon. The host's `sshd` is the service. Setup (`codeo serve install`, on the host) makes a key pair, puts the private key on a volume only the home container mounts, and adds one `authorized_keys` line for it with `command="codeo serve request"` and `restrict`, so that key can run nothing but the request script and gets no shell, no forwarding and no terminal. The home container runs `ssh <host> start <N> <branch>`; the script reads the words from `SSH_ORIGINAL_COMMAND`. The caller is authenticated by the key, and the same thing works unchanged against another machine, which is what #268 needs. Costs: the host must run `sshd`, the image gains `openssh-client`, and the home container must be able to reach the host's address (one `--add-host` on `docker run`).
- *B — a Unix socket in a directory mounted only into the home container* (the lean recorded in `issue.md`): `codeo serve` listens on a socket; only `codeo-home` has the directory mounted, and the file's permissions are the authentication. Nothing goes over a network. Costs: bash cannot listen on a socket, so the listener needs systemd socket activation or `socat`/`python3` on the host; it has to be kept running (a systemd unit); and it cannot reach a second machine, so #268 adds another transport and another authentication beside it.
- *C — a port on the host's loopback or Docker bridge, with a shared token:* like B with a TCP listener and a token file in place of the mounted directory. Reaches other machines later, but the token and the wire are then ours to protect (no encryption unless we add it), and the listener costs the same as B.
- *D — through the repository:* init pushes a request (a ref or a file) and a host-side loop polls origin and starts what it finds. Push access is the authentication and it needs no connection between the two at all, but it needs a polling daemon, answers in tens of seconds, and `status` and the refusal messages come back by another push.

I recommend A: it is the least code of ours that faces a caller, the authentication is `sshd`'s and not something we write, and it is the only one of the four #268 can take as it is. B is the simplest if this never leaves one machine.

**Answer:**
Go with the recommendation: A, SSH with a forced command (engineer, 2026-12-04: "Go with your picks").

### Q2 — Must this work from a home container opened in VS Code, or only one started with `codeo home`?

**Why it matters:** the home container needs something from the host to make the request (the key volume and the host's address under A; the socket directory under B). `codeo home` starts the container with `docker run`, which setup can extend. A home container VS Code creates takes its mounts from `devcontainer.json`, which every engineer and every project using the template shares: a mount added there applies on macOS and Windows too, and a bind mount whose host path is missing stops the container from starting at all.

**Options:**
- *`codeo home` only* (recommended): `devcontainer.json` is unchanged. In a VS Code-created home container init finds no service and prints the manual commands, as today, and the docs say so.
- *Both:* `devcontainer.json` gains a named volume (never a bind mount, so it cannot fail), and the host's address is found another way. More to test, and it changes the file #199 also edits.
- *Home on the host too:* a host clone named `codeo-home` (the #152 home role) has Docker already; init there could call `codeo issue` directly with no service. I would file that as its own issue and leave it out of this one; say so if you want it in.

**Answer:**
Go with the recommendation: `codeo home` only; `devcontainer.json` is unchanged (engineer, 2026-12-04: "Go with your picks").

### Q3 — The Claude login in the new container: a documented step, or done for you?

**Why it matters:** each issue container keeps its own login on its own volume (`/workspaces/.claude`), so a new `codeo-<N>` starts signed out. The issue lists signing it in as optional and unanswered.

**Options:**
- *Documented step* (recommended): after VS Code attaches, run `claude auth login` in its terminal, once per container. The service never touches a credential. The start script already lists the missing login as a TODO.
- *Copy the home container's login:* the host script copies the credential file from the home container's volume into the new one. No login step, but the service then reads and writes credentials, every issue container shares one session, and it breaks whenever Claude Code changes where the file lives.

**Answer:**
Go with the recommendation: a documented `claude auth login` step; the service never touches a credential (engineer, 2026-12-04: "Go with your picks").

### Q4 — #199 will change the same files: plan beside it, or after it?

**Why it matters:** #199 (branch `feat/199-give-containers-sandboxes-volumes-owner`, assignee kbajpai, step `init`, no footprint yet and no changed files) will edit `.devcontainer/codeo-container.sh`, `.devcontainer/devcontainer.json` and `.devcontainer/scripts/devcontainer-start.sh`, and it renames containers, volumes and images to carry the repository and a user. This plan calls `codeo-container.sh issue` and reports on `codeo-<N>` by name, and under Q1-A or B it also edits `.devcontainer/codeo-container.sh` (the home container's `docker run`).

**Options:**
- *Proceed and coordinate* (recommended): this plan keeps its own code in new files, asks `codeo-container.sh` for the container's name and state (never builds the name itself), and limits its edit to `codeo-container.sh` to the home container's `docker run` line. Whichever merges second rebases a small conflict.
- *Sequence after #199:* wait for #199 to merge, then plan against the new names. No conflict, but #199 has not been planned yet.
- *Re-scope:* make no edit to `codeo-container.sh` at all; setup prints the extra `docker run` arguments for the engineer to add. Weakens "no host terminal" only at setup time.

**Answer:**
Go with the recommendation: proceed and coordinate; new files, and `codeo-container.sh` edited only on the home container's `docker run` line (engineer, 2026-12-04: "Go with your picks").

## Notes



**Calls I made, each open to correction in an answer:**

- The home container and the service are on the same Linux machine in this issue. The request names no host, so #268 can add the choice of host without changing the request.
- `start` waits: init reports progress and ends only when the start script has printed `lock: took the lock for #<N> on <branch>` (the first acceptance criterion says "ends with `codeo-<N>` running … and its lock taken"). A first image build takes minutes; init says so and keeps waiting. `status <N>` reports missing, stopped or running and whether the lock is taken.
- The service refuses an existing `codeo-<N>` exactly as `codeo issue` does (no `--rebuild`, no `--yes` over the tracker's duplicate warning); init then prints the manual commands and the reason.
- The client is a script under `.devcontainer/scripts/`, called from the init overlay's `host-workflow` section (`.codeo/overlays/init.md` and its template). `skills/init/SKILL.md` is not changed, so no `skill:init` lease.
- The host side is new subcommands of the `codeo` command (`codeo serve …`) plus one request script, so validation is testable with `docker` stubbed, as `tests/host-launch.test.sh` does today.
- VS Code: documented steps only (Remote-SSH to the host when it is another machine, then Dev Containers: Attach to Running Container, `codeo-<N>`, folder `/workspaces/codeo-<N>`).
- One pull request. Docs moved: `.devcontainer/README.md` (a new section and line 497's "cannot run the commands for you"), `codeo.1` and the built-in help, `docs/first-workflow.md` and `docs/troubleshooting.md` where they describe the hand-off.

## Outcome

**Plan:** `docs/plans/2026-12-04-host-launch-service-267.md` — a plan under `docs/plans/` (ten tasks, one pull request); the protocol and setup are documented in `.devcontainer/README.md`, so no separate reference doc. Approved by the engineer on 2026-12-04, left unstaged.

**Decisions (Q1-Q4, all the recommendations):** the host's `sshd` is the service, with a forced command and `restrict` key whose private half lives on a `codeo-serve` volume mounted read-only into `codeo-home` only; fixed requests `start <N> <branch>`, `status <N>`, `ping`; only a home container started by `codeo home` gets the mount (`devcontainer.json` unchanged); the new container's Claude login is a documented `claude auth login` step; proceed beside #199, with new code in new files.

**Rejected:** a Unix socket in a mounted directory (needs a kept-running listener, cannot reach a second host for #268), a host port with a shared token, a request through the repository, and relaxing "no engine in the home container".

**Documentation the plan changes:** `.devcontainer/README.md`, `.devcontainer/codeo.1` and `codeo help serve`, `docs/first-workflow.md`, `docs/troubleshooting.md`, the init overlay and its template, `changelog.d/267.md`. Task 10 runs on the engineer's host. No task needs a lease and no invariants document is configured.

**Intake questions resolved:** how the home container reaches the service and authenticates (SSH key, Q1); the Claude login (documented step, Q3). The overlap check against #199 printed nothing.

### Footprint

```
files:      .devcontainer/codeo-serve.sh, .devcontainer/scripts/home-launch.sh, .devcontainer/codeo-container.sh, .devcontainer/Dockerfile, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, .codeo/overlays/init.md, templates/containers/**, templates/containers.manifest, tests/serve.test.sh, tests/home-launch.test.sh, tests/serve-live.sh, tests/host-launch.test.sh, tests/init-overlay.test.sh, tests/codeo-command.test.sh, tests/completion.test.sh, tests/codeo-help.test.sh, docs/first-workflow.md, docs/troubleshooting.md, docs/plans/2026-12-04-host-launch-service-267.md, changelog.d/267.md
wiki:       none
exclusive:  none
sequenced:  beside #199 — both edit .devcontainer/codeo-container.sh and .devcontainer/codeo; this plan keeps its edits to the home docker run line and a serve dispatcher (Q4)
```

## Log

- 2026-12-04 — Q1-Q4 raised · cost: codeo 1.0.14 · 2m · fable-5-2 83k in + 613k cached / 9k out
- 2026-12-04 — Q1-Q4 answered, plan drafted at .codeo/267/plan-draft.md, awaiting approval · cost: codeo 1.0.14 · 2m · sonnet-5-5 119k in + 622k cached / 19k out
- 2026-12-04 — planned: docs/plans/2026-12-04-host-launch-service-267.md · cost: codeo 1.0.14 · 82m · sonnet-5-5 266k in + 1.1M cached / 22k out
