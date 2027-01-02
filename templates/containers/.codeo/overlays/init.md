Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

## host-workflow

This skill runs in a **home checkout** (the host clone named `@CODENAME@-home`, or the home container) — the clone on `@BASE_BRANCH@`, holding no lock. A `.codeo/active`
here means this session is inside some issue's checkout: stop, and say to run `init` in a home
checkout. Another issue's workflow in its own container is no obstacle; that is the point.

Nothing is switched in the home checkout's clone — the branch is cut in a scratch worktree and
never checked out here — so uncommitted work here is not in the way and is never stashed or discarded.

After the claim push succeeds (and for a resume too), run `bash .devcontainer/codeo-track.sh add <N> branch <branch>` from the project root: it records the branch in the issue's tracking comment, and a second run changes nothing. Relay a `track:` line it prints in the closing message as `Tracking: not recorded — <the track: line>; add the row by hand`, then carry on.

Once the claim succeeds, `git worktree remove <scratch>`, then `git branch -D <branch>` (it is on
origin now, and the home checkout has no use for a local copy that would only go stale).

**This skill does not write `.codeo/active`** — it has no clone to write it in. The lock is taken
where it lives, from what the push carried: the issue's container is cloned from the pushed branch,
takes its lock from the `init.md` on it (`bash .devcontainer/scripts/devcontainer-start.sh`), and
every skill commits its dossier onto it as it goes.

**Hand off** to `/codeo:plan` — **in the issue's container.** This session is in a home
checkout, where no lock exists, so `plan` run here stops.

**Try the host service first.** From the project root, in the home container, after the claim push and
the tracking row, run `bash .devcontainer/scripts/home-launch.sh start <N> <branch>` with the longest tool timeout available (600000 ms) and act on its exit status. A first start builds an image and can take minutes; it keeps going on the host when the call times out or is cut off. In that case run `bash .devcontainer/scripts/home-launch.sh status <N>` and treat `running lock taken` as started (the exit 0 case below) before printing the manual commands. A `missing` or `running lock not taken` soon after a timeout can mean the start is still in progress, so check again with `home-launch.sh status <N>` before printing them:

- *exit 0:* the container `@CODENAME@-<owner>-<N>` is running on the host (the owner part of the name is the host's recorded login) with its lock taken (the service has printed
  `lock: took the lock for #<N> on <branch>`). Say so and print no manual command. Print the two steps left:
  attach VS Code to it (Dev Containers: Attach to Running Container…, `@CODENAME@-<owner>-<N>`, folder
  `/workspaces/@CODENAME@-<N>`), and sign in once in its terminal (the new container starts signed out — in
  `claude` mode run `claude auth login`; in `agy` mode start `agy` and sign in), then `/codeo:plan` there. The host that holds the container is the one named in the
  `home-launch: started on <name>` line; relay that line, and relay each `home-launch: skipped <name>: did not answer`,
  `home-launch: skipped <name>: docker did not answer` or `home-launch: skipped <name>: refused` line that came before it. When that host is not the machine the home container runs on, the VS Code step
  starts by connecting to that host first (Remote-SSH).
- *exit 3* (no service configured or reachable; it printed a `home-launch:` line): print the ways below that apply to the active engine, except for the line `home-launch: left to the caller`: that line means the caller (`codeo go`) starts the container itself, so print no command for the engineer to run and carry on. The caller (`codeo go`) starts the container; exit 3's other lines are unchanged. The line `home-launch: no host answered` means no pool host could take the start (each was down, up with its docker not answering, or up and refusing; a `skipped` line names which); say to run `bash .devcontainer/scripts/home-launch.sh ping` to see which.
- *exit 1* (the service refused or failed; it printed the reason line, `serve:` or `home-launch:`): print that reason line, then the ways below that apply to the active engine. A `@CODENAME@-<owner>-<N>` that already exists fails this way; remove it with codeo rm <N> first, or enter it as the second way explains. The reason `serve: failed: the container started but its lock was not taken` is the exception: the container exists and is running, so the manual commands would stop at "already exists". Do not print them; say to attach to the container (`codeo shell <N>`, or Dev Containers: Attach to Running Container…), read the TODO that `bash .devcontainer/scripts/devcontainer-start.sh` lists there, fix what it names, and run that script again, which retakes the lock.
- *exit 1 with `home-launch: refused: #<N> is already on <name>`* (the issue's container is already on a pool host): print that line and no manual command; say to run `codeo shell <N>` here, on the home machine; it opens the container on the host that holds it.
- *any other exit status, or the script missing:* treat it as exit 3 and say what was printed.

Whenever the service did not start the container, `plan` run here still stops, so
print the ways to open it that apply to the active engine (`claude` or `agy`), with the number and branch filled in. Tailor the launch/sign-in CLI to the active engine; in `agy` mode omit the Docker Sandboxes (`--sandbox`) route below because `codeo issue --sandbox` supports Claude only (`agy` uses `--container`), while in `claude` mode print all three routes:

- *In VS Code:* run Dev Containers: Clone Repository in Named Container Volume… (the
  unnamed variant never asks for a name), then give the repository URL with the branch in it,
  `https://github.com/@REPO_SLUG@/tree/<branch>`, a new volume named `@CODENAME@-<N>`, and the folder
  `@CODENAME@-<N>` (the folder names the container). This route records the branch row only; the
  container, image and volume are not recorded.
- *From a command line:* on the host, not inside this container, in a terminal, run
  `codeo issue <N> <branch> --container` (the `codeo` command keeps `codeo-container.sh` in its own home directory, so no clone of the project is needed on the host, and the script needs only Docker). From a host clone of the project, `bash .devcontainer/codeo-container.sh issue <N> <branch>` does the same. If `@CODENAME@-<owner>-<N>` exists (a stash being resumed), remove it first with `codeo rm <N>`, once `git status` in it shows nothing unpushed, or the command refuses. Then
  `codeo shell <N>` (from a host clone, `bash .devcontainer/codeo-container.sh shell <N>`) opens a shell in `@CODENAME@-<owner>-<N>`; start `claude` there in `claude` mode, or `agy` there in `agy` mode.
- *In a Docker Sandboxes sandbox (`claude` mode only — omit in `agy` mode):* on the host, the simplest is `codeo issue <N> <branch> --sandbox`, then `codeo open <N>` (VS Code) or `codeo shell <N>`: the `codeo` command keeps `codeo-sandbox.sh` (downloaded from `.sbx/codeo-sandbox.sh` on `@BASE_BRANCH@`) and the `@CODENAME@-<N>` clone in its home directory. Without it, put `codeo-sandbox.sh` in a folder outside the project clone, because the script makes the `@CODENAME@-<N>` clone in the folder it runs from, and run `bash codeo-sandbox.sh issue <N> <branch>`, then `bash codeo-sandbox.sh open <N>` or `bash codeo-sandbox.sh shell <N>` there. A sandbox is ended with `codeo rm <N>` (which runs `bash codeo-sandbox.sh end <N>` in that folder), not with `docker rm`.

Whichever route, when the container has started its start script prints
`lock: took the lock for #<N> on <branch>`; then run `/codeo:plan` there. If the start script
lists a TODO instead, that comes first.

If the issue's container has commits it never pushed, re-running
`bash .devcontainer/scripts/devcontainer-start.sh` there retakes the lock rather than a new clone.

## role-guard

Run `bash .devcontainer/scripts/role.sh --check init` from the project root. Exit 0: go on. Exit 1: print its one line to the engineer and stop; that is the whole answer and nothing in this session lifts it. Exit 2: report its `role:` line and go on. Any other exit (the script is missing, or failed): report what it printed and go on.

Then, when the check exited 0, run `bash .devcontainer/scripts/home-sync.sh` from the project root and relay the one line it prints (it prints nothing when the checkout is current). It never stops the skill: go on whatever it printed or exited, and when the file is missing say so in one line and go on.
