# Troubleshooting

What stops a step, what each /codeo:doctor check means and how to fix it, and two install problems.

[README](../README.md)

The entries are in three groups. *During a workflow* covers what stops a step while you work an issue: a refused skill, a lock that is not yours, a step that stopped half way, and a card that is not Ready. *Checks from /codeo:doctor* covers each check `/codeo:doctor` reports when codeo is not ready in a project. *Installing and the pin* covers two problems with `claude plugin` and `install.sh` that `/codeo:doctor` does not check. Each entry gives the symptom, the cause and the fix.

## During a workflow

<details>
<summary>During a workflow (43 entries)</summary>

**A role-guard refusal.** The skill guard is the project's own: it is this project's role check, run at the start of each skill. A plain `/codeo:setup` project has none, and `/codeo:setup --containers` installs `.devcontainer/scripts/role.sh` and the role-guard overlays, so such a project can be refused. If you meet a refusal, you are in a project that has added the guard; [docs/home-checkout.md](home-checkout.md) and [.devcontainer/README.md](../.devcontainer/README.md#roles-and-the-guard) describe it. To add a guard to your own project, see [Adopting the guard in your project](home-checkout.md#adopting-the-guard-in-your-project).

- **Symptom.** The skill stops with one line that starts `/codeo:<skill> can't run here:` or says where the skill runs. For `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` in a container locked for another issue it reads `/codeo:<skill> runs in issue #<N>'s container, but this checkout's role is mismatch:<N>:<folder> (issue #<N>).`; for the home skills (`/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup` and `/codeo:wiki` (once the project has added its role-guard overlay for it)) it names `a home checkout (the host clone named <codename>-home, or the home container)` in place of `issue #<N>'s container`.
- **Cause.** The skill belongs in another checkout. `/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup` and `/codeo:wiki` (once the project has added its role-guard overlay for it) run in a home checkout; `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` run in the issue's own checkout.
- **Fix.** Run the skill in the checkout the line names. Nothing you say in the session lifts a refusal. In a dev container, a line with `role stale:<N>` says what became of the workflow: finished (`/codeo:cleanup` in a home checkout prints how to remove the container and, once you say you removed it, records that so the next run does not list the issue again unless it fails a proof, in which case it is still listed), stashed (`/codeo:init #<N>` in a home checkout is the way back, never the start script, and the old container is removed on the host first) or abandoned (nothing more runs there; check the branch is still on origin before removing the container). A workflow that is live but lost its lock is fixed by re-running `bash .devcontainer/scripts/devcontainer-start.sh`. The `stale` row of [.devcontainer/README.md](../.devcontainer/README.md#roles-and-the-guard) has the full list. A clone named `<codename>-home` that reads as `stray` needs `jq` installed; see [docs/home-checkout.md](home-checkout.md).

```
/codeo:plan runs in an issue's checkout, but this checkout's role is home.
```

The plugin also ships an edit guard, `hooks/home-guard.sh` (registered in `hooks/hooks.json`), which acts in the session's project (and its worktrees) when that project has `.devcontainer/scripts/role.sh`, and allows the call when it cannot find out the role. In a checkout whose role is `home`, `stale:?` or `stray`, Edit, Write, NotebookEdit and git writes through Bash are refused with one line, among them `commit`, `push`, `merge`, `rebase`, `cherry-pick`, `revert`, `am`, `apply`, `reset`, `stash`, `tag`, `add`, `rm`, `mv`, `restore`, `checkout -b`, `-B` or `--orphan`, and `switch -c`, `-C`, `--create`, `--force-create` or `--orphan` (the full list is in [The edit guard](home-checkout.md#the-edit-guard)). The way out is `/codeo:issue`, then `codeo issue <N>`, then the work in that issue's checkout. The `.codeo/` exemption covers Edit, Write and NotebookEdit of a path under `.codeo/`, `git add`, `rm`, `mv` and `restore` when every pathspec is `.codeo` or under it, and `git commit` without `--amend`, `--only`, `--include` or `--` when everything it would commit is under `.codeo/`; any other path or git write is refused. Starting Claude Code with `CODEO_HOME_EDITS=allow` in the environment switches the guard off for that session (only the exact value `allow` counts); see [The edit guard](home-checkout.md#the-edit-guard).

**`/codeo:init` printed the manual commands instead of starting the container.** This applies to a Linux, macOS or WSL2 host that runs the host service, or to a pool of such hosts.

- **Symptom.** `/codeo:init` run in the home container ends by printing `codeo issue <N> <branch>` and the rest for you to run on the host, or prints a `serve: refused:` or `serve: failed:` line first.
- **Cause.** The container could not be started from the home container: the service is not installed on the host; the home image has no `ssh` (`home-launch.sh` exits 3 with "ssh is not installed"; add `openssh-client` to the `apt` line of the project's `.devcontainer/Dockerfile`, commit it to the base branch and run `codeo home --rebuild`); `sshd` is not running, or a firewall blocks the Docker gateway address; the home container has no `codeo-serve-<owner>` volume mount; or a container `codeo-<owner>-<N>` already exists, which `codeo-container.sh` refuses to replace (the host answers `serve: failed:`). With a pool of hosts there are more causes: no host could take the start, each down or with its docker not answering (`home-launch: skipped <name>` lines, then `home-launch: no host answered`, then the manual commands); the issue's container already exists on one of them (`home-launch: refused: #<N> is already on <name> (…)`, with no manual commands, because they would stop at "already exists"); a pool host has a `codeo` that predates the pool, so `codeo serve add` could not enrol it until `codeo update` ran there; a macOS host has Remote Login off, so its `sshd` does not answer; or the host's `serve.conf` records another login, so `codeo serve add` is refused with `serve: this host records the login <recorded> but the key belongs to <sent>: run codeo serve uninstall here first`.
- **Fix.** On the host, run `codeo serve check`, and, on a host that is not a worker, `codeo serve install` when it reports something missing; on a worker, run `codeo serve remove <name>` and then `codeo serve add` on the controller. Start `sshd` and let containers reach its port. For a home container without the volume, run `codeo home --rebuild`. For an existing container, attach to it, or remove it with `codeo rm <N>` once `git status` there shows nothing unpushed. If every start fails with `serve: failed: track: …`, run `gh auth login --insecure-storage` as the engineer who owns the install: a `GH_TOKEN` set only in a shell profile, or a token in the default keyring, is invisible to `sshd`, while the token stored by `--insecure-storage` sits in gh's hosts file, which `sshd` sessions read (in plain text, which is its cost). A host that was down at the start is named on a `home-launch: skipped <name>: did not answer` line while the container starts on another one; in the home container, `bash .devcontainer/scripts/home-launch.sh ping` prints `serve: ok` when the service answers and says why when it does not, and with a pool one `<name>: serve: ok` line per host that answers and `<name>: did not answer` for each that does not. A pool host that `codeo serve add` rejects needs `codeo update` run on it first, and `ssh <user>@<address> "bash -lc 'command -v codeo'"` must print a path there (`~/.local/bin` on `PATH` in `~/.profile` or `~/.bash_profile`, because a login shell does not read `~/.zshrc`); the home machine needs the home image (`codeo home --rebuild`). On a Mac, turn on Remote Login (System Settings > General > Sharing). For the refusal that names two logins, run `codeo serve uninstall` on that host, then run `codeo serve remove <name>` and `codeo serve add` on the controller. For `already on <name>`, attach to that container, or remove it with `codeo rm <N>`, which finds the host that holds it. See [Starting an issue's container from the home container](../.devcontainer/README.md#starting-an-issues-container-from-the-home-container).

**`serve: failed: could not reach origin`.** This applies to a host that runs the host service.

- **Symptom.** `/codeo:init` prints `serve: failed: could not reach origin`, followed by the last line `git` printed, and then the manual commands.
- **Cause.** The host could not check the issue's branch on origin: no network, a credential `git` was refused, or a `git` call that ran over 60 seconds. This is a failure, not a refusal: the branch may well exist. A branch that is not on origin, or that holds no `.codeo/<N>/init.md`, is refused instead (`serve: refused: …`).
- **Fix.** On the host, run `git ls-remote --heads <repository> <branch>` as the engineer who owns the install, fix what it reports (the network, or a credential `git` can read without a prompt), and run `/codeo:init` again.

**`track: could not update tracking comment <id> on #<N>`.** This applies to a project with containers.

- **Symptom.** A container starts, but its rows are missing from the issue's tracking comment, and the start printed `track: could not update tracking comment <id> on #<N> (gh: Resource not accessible by personal access token (HTTP 403); a fine-grained token needs Issues: Read and write); add this row by hand: | container | ... |`.
- **Cause.** The token `gh` uses is a fine-grained token that can read the repository but not write issue comments. A public repository can be read with no permission at all, so reads work while the write is refused. The text in the parentheses is the first line of `gh`'s own answer, with credentials replaced by `<redacted>`.
- **Fix.** Give the token *Issues: Read and write* on the repository, or sign in with a classic token (`gh auth login`, with `--insecure-storage` on a host reached over ssh). Then add the rows the line printed by hand.

**`home-launch: skipped <name>: docker did not answer`.** This applies to a pool of hosts.

- **Symptom.** `/codeo:init`, or `bash .devcontainer/scripts/home-launch.sh status <N>` or `ping`, names a host as skipped with `docker did not answer`, and the container starts on another host; or `codeo shell`, `codeo rm` or `codeo done` prints `codeo: skipped <name>: docker did not answer`, or stops with `no pool host holds #<N> (it may be on a host that did not answer: …)`.
- **Cause.** The host's `sshd` answered but its docker did not reply within `CODEO_POOL_TIMEOUT` seconds (a positive number; default 20, and 0 or anything else is 20): the daemon is stopped or hung. A host that does not answer at all is `skipped <name>: did not answer`, and a host that refuses is `skipped <name>: refused`.
- **Fix.** Start or restart docker on that host and run the command again. Set `CODEO_POOL_TIMEOUT` higher where a slow host is only slow. The stop with `(it may be on a host that did not answer …)` is deliberate, because that host may hold the container; `--sandbox` acts on a local sandbox instead.

**`serve: no login recorded: run codeo serve install`, or `serve.conf login:` on `codeo serve check`.** This applies to a host that runs the host service.

- **Symptom.** A request from the home container (`start`, `status` or `holds`) is refused with `serve: no login recorded: run codeo serve install`, or `codeo serve check` exits 1 with `serve.conf login: no login recorded; run codeo serve install` or `serve.conf login: records <login> but gh says <login>; run codeo serve install`.
- **Cause.** A request names the container for the login `codeo serve install` recorded as `owner=` in `serve.conf`, read from `gh` when `install` ran, not the login `gh` answers; `sshd` sessions often cannot reach `gh`'s credentials. `serve.conf` has no login, or the host's `gh` login changed after `install`.
- **Fix.** On the host, run `codeo serve install` again, then `codeo serve check`. `check` itself needs `gh` signed in on the host: without it, it stops with `cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)`.

**`serve: this host is a worker …` or `serve: this host is the controller …`.** This applies to a host that runs the host service or is a pool host.

- **Symptom.** `codeo serve install`, `authorize` or `deauthorize` exits 1 with one of `serve: this host is a worker (<name>) of another controller's pool: run codeo serve remove <name> on that controller, or codeo serve uninstall here, before codeo serve install`, `serve: this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first`, `serve: this host is already a worker for another controller's key: …`, `serve: this host is already in the pool as <name>: run codeo serve remove <name> on the controller first`, `serve: bad name: local is reserved for the controller` or `serve: this host is the controller: deauthorize is for workers; run codeo serve uninstall to remove the service here`. `codeo serve check` prints `role: worker (<name>)` or `role: controller`, and on a controller it can fail with a second `codeo-serve` line in `authorized_keys`.
- **Cause.** A pool has one controller; every other host is a worker. A host that `codeo serve add` enrolled is a worker and cannot run `install`; a host that ran `install` is the controller and cannot be enrolled as a worker, given a second key or a new name. The refusal writes nothing. A second `codeo-serve` line on a controller is another controller's key, left by an `authorize` that an older `codeo` accepted; `check` reports it and nothing removes it.
- **Fix.** To make a worker a controller, run `codeo serve remove <name>` on its controller, or `codeo serve uninstall` on the worker (it needs neither `gh` nor Docker and prints the `remove` to run on the controller), then `codeo serve install`. To make the controller a worker, run `codeo serve uninstall` on it first, then `codeo serve add` from the other controller. For a name change, run `codeo serve remove <name>` on the controller, then `codeo serve add` again. For the second line, open `~/.ssh/authorized_keys`, delete the `codeo-serve` line whose key is not this host's own (`check` reports how many other lines there are, not which), and run `codeo serve check` again.

**`codeo: home|go|done: this host is a worker …`, or `pool: this host is a worker …`.** This applies to a pool host.

- **Symptom.** `codeo home`, `codeo go <N>` or `codeo done <N>` prints `codeo: <command>: this host is a worker (<name>); run codeo <command> on the controller`, or `codeo serve add`, `remove` or `hosts` prints `pool: this host is a worker (<name>): run codeo serve <verb> on the controller`, and exits 1. `codeo serve add` and `remove` on a host with no `serve.conf` print `pool: this host is not a controller: run codeo serve install here first`.
- **Cause.** `add`, `remove`, `hosts`, `home`, `go` and `done` run only on the controller. The host is a worker because `codeo serve add` ran `authorize` on it. On macOS the refusal comes before the keychain check.
- **Fix.** Run the command on the controller. To use this host as a controller instead, take it out of the pool (`codeo serve remove <name>` on the controller, or `codeo serve uninstall` here) and run `codeo serve install`. `codeo issue`, `shell`, `rm`, `list` and `open` run on a worker.

**A finished issue that `codeo done` will not remove.** This applies to a project with containers.

- **Symptom.** `codeo done <N>` prints `done: #<N> is not finished: <proof> failed; nothing removed`.
- **Cause.** The command proves the issue finished before it removes anything, and `<proof>` names the first proof that failed: `issue` (the issue is not closed), `pull-request` (no merged pull request, or no `.codeo/done/<N>` on the base branch), `branch` (the branch is still on origin), `dossier` (a dossier is still on a branch) or `lease` (the issue still holds a lease).
- **Fix.** Finish what the proof names (merge the pull request, delete the branch, release the lease) and run `codeo done <N>` again. `/codeo:cleanup` lists the same proofs for every finished issue; it stops with `the overlay's <key>: keeps a placeholder the script does not expand: {word}` when the overlay's `command:` or `fallback:` uses a `{word}` placeholder the script cannot fill, and the fix is the overlay.

**A container that `codeo` will not touch because it belongs to someone else.** This applies to a project with containers.

- **Symptom.** `codeo rm`, `codeo shell` or `codeo issue` (also with `--rebuild`) prints `codeo-<owner>-<N> belongs to <other>; nothing was touched (pass --override "<words>" to act on it anyway)`, or `codeo-<owner>-<N> belongs to repo <repo>, not <this repo>; nothing was touched`, and exits 1. A label that cannot be read is refused the same way: `could not read the owner of <name>; nothing was touched`. When `CODEO_OWNER` is set, a `note: CODEO_OWNER is ignored` line comes first.
- **Cause.** The container carries the `codeo.owner` and `codeo.repo` labels it was made with. `codeo` reads them with `docker inspect` before it starts, restarts, stops or removes anything, and acts only on a container of the caller and of this repository. The caller is the GitHub login `gh api user` answers on the host; `CODEO_OWNER` does not choose it. `codeo rm --force` does not lift the refusal (`shell` and `issue` have no `--force`: they exit 1 and start nothing). The repository is `CODEO_REPO_URL` when set, else this project's own, as for `codeo-container.sh`, so a container made against a fork is refused unless `CODEO_REPO_URL` names the same fork. With no container listed, `codeo rm <N> --force` reads the volume's labels the same way and refuses a volume of another owner or repository (`volume <name> belongs to <other>; nothing was touched`) or one it cannot read, and a volume with no owner label (`volume <name> has no owner label; nothing was touched. If it is yours, inspect it with docker volume inspect <name> and remove it with docker volume rm <name>`). Two owners whose names make the same container name are told apart, for the container and its `/workspaces` volume, by the raw label, and the second is refused; the `gh` and `git` credential volumes carry no label and are shared by owners with the same slug. A container with no `codeo.owner` label is refused too, and `--force` and `--override` do not lift that.
- **Fix.** Let the other owner run the command, or act on that owner's container on purpose with `--override "<words>"` on `codeo rm`, `codeo shell` or `codeo issue`. The words are recorded as `- <date> — override: <login> over <owner>: "<words>"` in the issue's tracking comment before anything changes; when the record fails, nothing is touched. `--force` does not stand in for it, `codeo home` has none, and a sandbox has no owner, so `--override` with `--sandbox` is a usage error. When a pool host holds the container, `--override` is not sent there: run the command on that host. For a repository mismatch, run the command from the project the container belongs to. For an unreadable label, fix what `docker inspect <name>` reports and run the command again.

**A sandbox that `codeo-sandbox.sh issue` refuses after the start script ran.** This applies to a project with sandboxes.

- **Symptom.** `codeo-sandbox.sh issue` exits 1 with one `codeo-sandbox:` line, one of: `could not read the sandbox's lock in codeo-<N>: run <sbx> exec codeo-<N> bash .devcontainer/scripts/container-name.sh --docker to see why, then run issue <N> <branch> again`; `the sandbox is codeo-<N> but its clone holds no workflow lock: run /codeo:init #<N> on its branch, then issue <N> <branch> again`; `the sandbox is codeo-<N> but its lock is for codeo-<M>: end it and run issue <M> <branch>`; `the sandbox codeo-<N> does not hold <repository> (its origin is <origin>): end it with codeo-sandbox.sh end <N>, then run issue <N> <branch> again`. `<sbx>` in the first message is `sbx`, `sbx.exe` or the command `CODEO_SBX` names. `<origin>` reads `unreadable` when the origin cannot be read.
- **Cause.** After the start script, `issue` proves the sandbox is the issue's and the project's before it reports success. The clone's lock must name the sandbox, and the clone's `origin` must be the project's repository. An existing clone is checked the same way before the sandbox is created, and a clone of another repository stops `issue` with `<dir> does not hold <repository> (its origin is <origin>): move it away, then run this again`. The origin is compared as host and path, with `CODEO_REPO_URL` replacing the project's repository when it is set. The details are in [`.sbx/README.md`](../.sbx/README.md).
- **Fix.** For the first message, run the command it prints to see why the lock cannot be read. For the second, run `/codeo:init #<N>` on the branch in the sandbox's clone, then `issue <N> <branch>` again. For the third, end the sandbox and start the issue it names. For the fourth, end the sandbox with `codeo-sandbox.sh end <N>`: its clone is another repository's.

**`cannot tell who you are`.** This applies to a project with containers.

- **Symptom.** `codeo list` (only when `docker` is installed and answers), `home`, `open`, `rm`, `shell`, `issue`, `serve install`, `serve check`, `serve uninstall`, `serve add` or `serve remove` prints `cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)` and exits 1 with nothing touched, except that `serve uninstall` on a worker does not ask `gh` and finishes, and on any other host has already removed its `authorized_keys` line, `serve.conf` and `docker-config/config.json`; the volume is left, as are `serve.known_hosts`, `pool.conf` and `pool.known_hosts`, which `serve uninstall` never removes. The line's prefix names the script that asked: `codeo:` from `list`, `open`, `rm <N>` and `shell <N>`; `codeo-container:` from `home`, `issue` and `shell home`; `serve:` from `serve install`, `serve check` and `serve uninstall`; `pool:` from `serve add` and `serve remove` (there is no `codeo pool` command), and from `rm <N>` and `shell <N>` when `pool.conf` lists a host and `docker` is installed, because the pool is asked which host holds the container first.
- **Cause.** The owner of a container is the caller's GitHub login, read with `gh api user` on the host. `gh` is missing, signed out or unable to read its token there, or its answer holds white space. On a macOS host reached over ssh, `gh` cannot read a token kept in the locked login keychain. `CODEO_OWNER` is not read as an identity, and `codeo serve` reads the login each time it runs, except that a request from the home container (`start`, `status`, `holds`) uses the login `codeo serve install` recorded in `serve.conf`.
- **Fix.** Run `gh auth login` on the host (not inside the container) and run the command again. On a macOS host reached over ssh, run `gh auth login --insecure-storage` there, which keeps the token in `gh`'s own file instead of the keychain.

**A container or volume with no owner label.** This applies to a project with containers.

- **Symptom.** `codeo rm`, `codeo shell` or `codeo issue` prints `<name> has no owner label (made before containers had an owner, or opened by VS Code); nothing was touched. If it is yours, inspect it with docker inspect <name> and remove it with docker rm <name>`, or, for a volume, `volume <name> has no owner label; nothing was touched. If it is yours, inspect it with docker volume inspect <name> and remove it with docker volume rm <name>`. `codeo list` shows the container with the kind `unowned`.
- **Cause.** Only the owner label proves a container is the caller's. A container opened through VS Code, one made before owners and one whose label is the OS user name rather than the GitHub login carry none that names the caller, so `codeo` does not act on it. `--force` and `--override` do not lift the refusal.
- **Fix.** Inspect it, and when it is yours remove it with `docker rm <name>` (or `docker volume rm <name>`) or from VS Code, then start the issue again with `codeo issue <N>`.

**A volume that is not reused.** This applies to a project with containers.

- **Symptom.** `codeo home` or `codeo issue` prints `volume <name> belongs to <owner> (repo <repo>, branch <branch>); not reused: docker volume rm <name> once nothing in it is needed`, or `volume <name> has no owner record; not reused: docker volume rm <name> once nothing in it is needed`, or `could not read the labels of volume <name>; not reused`, and exits 1 with the old container, if any, as it was.
- **Cause.** A volume is created with the labels `codeo.owner`, `codeo.repo` and `codeo.branch`, and an existing one is reused only when all three match the caller, the project and the branch. A volume with no `codeo.owner` label is refused, because its clone may hold another owner's or another branch's work.
- **Fix.** Check that nothing in the volume is needed (`git status` in its clone), then run the `docker volume rm <name>` command the line prints and the command again; it creates the volume with labels.

**A codeo older than the one that last worked the issue.**

- **Symptom.** A step stops with `codeo: #<N> was last written by codeo <X>, this is codeo <Y>; update this codeo to <X> or newer (docs/updating.md)`, or, for a stamp that is not `X.Y.Z`, `codeo: #<N> has a codeo version stamp this codeo cannot read (<stamp>); update this codeo (docs/updating.md)`. `--override` does not lift either.
- **Cause.** The lock (its `codeo:` line) or the issue's dossier (the `cost: codeo <version>` of the bullets under `## Log` in each file of `.codeo/<N>/`, outside code fences) carries the version of a newer codeo, written by a teammate's session. Nothing else in a dossier counts as a stamp. This codeo may read what that one wrote wrongly, so it does not act on it. A stamp that is not `X.Y.Z` cannot be compared, so the second line names it, and updating does not lift it: correct the stamp in the lock (`.codeo/active`) or in the `## Log` line the refusal's `<stamp>` came from.
- **Fix.** Update codeo to `<X>` or newer, as in [Version skew](updating.md#version-skew), restart every open Claude Code session, and run the step again.

**A lock that is stuck or not yours.** Every step after `/codeo:init` checks the workflow lock file first. The file belongs to one checkout (it is not committed), and `/codeo:close` removes it when the workflow ends, is stashed or is abandoned (the dev container start script also removes an empty one).

- **Symptom.** A skill stops and says there is no lock; or says the lock's `branch` differs from the branch you are on; or says the lock names a different issue from the one you asked for; or `/codeo:init` refuses because a lock already exists; or a `lock: TODO …` line appears.
- **Cause.** No lock means the step before was skipped, or you are in another checkout. A branch mismatch means someone switched branches or the lock is stale. The other two mean this checkout already holds a workflow. A `lock: TODO …` line means the lock script could not finish part of its work, and the line says which.
- **Fix.** For no lock, run `/codeo:init #<N>`. For a branch mismatch, switch back to the branch the lock names (`git switch <branch>`), or finish the workflow there with `/codeo:close` or `/codeo:close --stash`; do not edit `.codeo/active` to make it agree with the branch. For another issue, finish or stash that one first, in its own checkout. When `/codeo:init` refuses, run it in another checkout (a second clone or a `git worktree`), or finish this workflow with `/codeo:close`. For a `lock: TODO …` line, do what it says, except as set out here: the example below is the one case where you edit the lock, by writing the volume name into its `volume:` line (`docker volume ls` on the host lists the volumes). For a TODO that says no single `init.md` names the branch and found 0, run `/codeo:init #<N>`. For a TODO that says the issue is stashed or abandoned, `/codeo:init #<N>` resumes a stashed issue; for an abandoned one it stops with the `claim: #<N> was abandoned …` line, and there are two ways on: say in so many words that you are taking the work up again, or delete the old branch on origin and run `/codeo:init #<N>` again (the card must then be Ready; see "A card that is not Ready" below). When the TODO says it found more than one, more than one `init.md` names the branch (several live dossiers or, when none is live, several archived under `.codeo/done/` that the base branch does not have yet); despite the line's "run init for the issue", `/codeo:init` does not fix it: settle by hand which issue owns the branch, then re-run the script. For a TODO that says the local branch holds commits the branch it would check out lacks (`origin/<branch>` or the current `HEAD`), or that the branch `HEAD` is on and `origin/<branch>` have diverged, reconcile by hand (the `git log --oneline …` command the line prints shows the commits) and re-run the script; `/codeo:init` does not fix it. Taking a lock that exists only prints `lock already taken`.

A step that stops on the lock prints one of three `codeo:` lines: `codeo: #<N> belongs to <owner> (claimed) — you are <login>; …` (`(last resumed <date>)` after a resume), `codeo: #<N> is assigned to <assignees>, not <login> — …` or `codeo: this checkout was locked by <user>, you are <login> — …`. Usually this means the issue is someone else's: the owner is the login on the last resume line of the pushed `init.md`, else its `Owner` row, and you must also be among the issue's assignees **when it has any** and be the login that took the lock (its `user:` line). If you are the recorded owner but not an assignee, the line ends `add yourself: github.sh issue assignee-add <N> <login>`; run it. Ask the owner, or take the work over for good with `/codeo:init #<N>`, whose resume path records you as the new owner. To go on once, without changing the owner, tell the skill in so many words that you are taking the workflow over: it runs `lock.sh verify --override "<your words>"`, which passes that one call and records an `override:` line under `## Notes` of `init.md`. A refusal that says ownership could not be checked (origin unreachable, or the issue unreadable) is not lifted by an override: fix the connection and run the step again. When `github.sh user whoami` cannot name a person, `/codeo:init` and `lock.sh take` stop with `codeo: <login> is a Bot account, not a person: sign in with your own GitHub login` or `codeo: cannot tell who you are: …`, and `lock.sh take` prints it as a `lock: TODO — no lock taken: …` line. Sign in with your own GitHub login; `CODEO_GITHUB_LOGIN` counts only in a hosted web session.

```
lock: TODO — could not read the workspace volume's name from /proc/self/mountinfo: fill the lock's volume line in by hand (docker volume ls on the host)
```

Another `lock: TODO` line, specific to a container lock, is `--sandbox needs a name of letters, digits, ., _ and -: the lock records a volume instead`. The sandbox name the dev container start script passes (the first line of the sandbox marker, else the clone folder's name) is not made of letters, digits, `.`, `_` and `-`, or does not start with a letter or digit, so the lock carries a `volume:` line instead of a `sandbox:` line. Give the sandbox a name made of those characters (`/codeo:close` removes the lock when the workflow ends, and the next lock records the sandbox).

**A step that says another session is live.** Every step after `/codeo:init` runs `lock.sh verify`, which also looks for a session of another login, or of the same login on another machine, that has beat on the issue in the last 15 minutes.

- **Symptom.** The step stops with exit 3 and prints one line per such session: `codeo: #<N> is live in another session — <user> on <machine> (<host>), <age> ago; ask the engineer, then run verify again with --confirm-live "<their words>"`.
- **Cause.** Someone else, or you in another checkout, is working the same issue right now, and the lock alone cannot tell the two sessions apart.
- **Fix.** Answer the question the skill asks. On your words in so many words that you are carrying on alongside that session, the skill runs `lock.sh verify --confirm-live "<your words>"` and the step goes on. Otherwise stop the other session first. `--no-live` skips the check; a step runs it only when you say so. Details: [handoff.md](handoff.md).

**A second `/codeo:init` refused by the claim.**

- **Symptom.** `/codeo:init #<N>` stops with one of three lines. `claim: #<N> is claimed by <claimant> on <branch> since <date>` is printed by `claim.sh --claimed` before a branch is cut, when no branch on origin carries `.codeo/<N>/`; `claim: the claim ref for #<N> cannot be read or its message does not parse` is the same check when the claim's message cannot be read. When two inits race, `claim.sh` exits 2 and prints `claim: #<N> is already claimed by <claimant> on <branch>, since <date>; resume it there, or delete <branch> and codeo-claim/<N> on origin to start over` (or, when the claim's message cannot be read, `claim: #<N> is already claimed on origin (codeo-claim/<N>), and its message does not parse; delete codeo-claim/<N> on origin to start over`).
- **Cause.** An earlier `/codeo:init` already pushed the issue's claim ref `codeo-claim/<N>` together with its branch, so a second one is refused rather than starting a second workflow on the issue.
- **Fix.** It depends on the line.
  - After a race (the `is already claimed by` line, exit 2), the winner's workflow is live on the branch the line names, in the checkout or container that created it, and the work goes on there; the line's own `resume it there` says so. A second `/codeo:init #<N>` is for a checkout that was lost, not for this case: run by the issue's assignee, it finds no stash, reads the run as a lost-checkout resume, records a lost-container line and opens a second checkout of the live workflow; run by anyone else, it stops at its assignee check (step 3), naming the assignee. The checkout that lost the race is left with its draft `.codeo/<N>/`, which the engineer deletes.
  - For `is claimed by <claimant> on <branch> since <date>` and for the unreadable claim, no branch on origin carries the dossier, so a second `/codeo:init #<N>` stops: at the same line, or, when the issue is assigned to someone else, at its assignee check (step 3) with a line naming the assignee. Delete the branch the line names, if it exists on origin (the unreadable claim names none), and `codeo-claim/<N>` on origin, then run `/codeo:init #<N>` again; or restore `.codeo/<N>/` on that branch, which makes it a resume candidate.

**A lease take refused, or a steal.**

- **Symptom.** Each message below is printed after an `intake:` prefix. `intake.sh lease take` stops with `<resource> is leased to #<M> — record the wait with 'lease wait', or ask its holder` (another issue holds it), or `<resource> is #<M>'s turn — it has waited since <time> and keeps right of way while the lease is held` while the lease is held, or `… keeps right of way until <time>` after its release, then `; record your own wait with 'lease wait', or ask #<M>` (another issue is queued ahead). `intake.sh lease steal` stops, among others, with `<resource> is #<M>'s turn — it has waited since <time> and keeps right of way while the lease is held; a steal does not jump the queue`, `#<N> already holds <resource> — there is nothing to steal`, or `cannot read the live signals (<reason>) — not stealing <resource> from <holder> blind`.
- **Cause.** A lease is exclusive. A wait recorded with `lease wait` keeps right of way for `CODEO_LEASE_GRACE_SECONDS` (default 3600) once the lease frees, and a take by any other issue is refused until then.
- **Fix.** Record your wait with `intake.sh lease wait <resource> <N>`, or ask the holder to release. `intake.sh lease steal <resource> <N> "<reason>"` takes a lease from a holder that has gone quiet, and a step runs it only on the engineer's words. It is refused while the holder's live signal is fresh. Unless you are the lease issue's recorded owner, it is also refused until the holder's last sign of life is older than `CODEO_LEASE_STALE_SECONDS` (default 86400). The owner, running it for the same issue from another checkout, passes `lock.sh verify --no-live` and needs no wait.

**An `archive:` line from `/codeo:close`.** `/codeo:close` moves the dossier with `scripts/archive.sh` before it opens the pull request, and on a send-back or a stash moves it back with `scripts/archive.sh --undo`.

- **Symptom.** `/codeo:close` stops and reports one line that starts `archive:`. It reads `archive: <path> does not exist; nothing moved`, `archive: <path> already exists; nothing moved` or `archive: <path> is not tracked; nothing moved`, with `<path>` such as `.codeo/<N>` or `.codeo/done/<N>`. `archive: usage: archive.sh [--undo] <issue>` and `archive: not inside a git repository` are the script's other two refusals.
- **Cause.** The script checks before it moves anything and touches nothing when it refuses. The source folder is missing, the source folder has no file tracked by git, or the destination already exists, so that a move would nest the folder inside it. The path in the line is the one in the way.
- **Fix.** Look at the path the line names and settle it yourself: `/codeo:close` adds nothing to the line, does not merge and does not overwrite. Then run `/codeo:close` again; it works out where the workflow stands from the dossier and GitHub.

**A step that was interrupted.** Every step resumes from its dossier file in `.codeo/<N>/` and from GitHub, not from the conversation.

- **Symptom.** A session ended part way, a push failed, or a step is waiting on an answer.
- **Cause.** The session ended, a push failed, or a question was left unanswered.
- **Fix.** Run the same command again. An unanswered question is a `### Q<n>` heading in `.codeo/<N>/<step>.md` with an empty `**Answer:**`: write your answer under it and run the command again. A failed push is loud; the commit stays on your machine until the push lands, so push again before you continue elsewhere. `/codeo:close` is safe to repeat at any point. If `/codeo:init` stops half way, the next run reports a leftover local branch and the `git worktree remove --force <scratch>` and `git branch -D <branch>` commands that remove it; run them, then run `/codeo:init #<N>` again. Contributors to codeo can check a dossier's shape with `bash scripts/dossier-check.sh .codeo/<N>` (see [CONTRIBUTING.md](../CONTRIBUTING.md)).

**A `codeo go` whose headless init or verify failed.** `codeo go` prints `codeo: go: init: <reason>` or `codeo: go: verify: <reason>`, then the run's result text.

- **Symptom.** `go: init:` says the run did not succeed or was denied permission, and `go: home:` says `jq` or `claude` is not installed; `go: verify:` says the run pushed no branch holding `.codeo/<N>/init.md`, or that several branches hold it.
- **Cause.** Either `jq` or `claude` is not installed, and `codeo go` stops at the `home` step before it writes to the board or starts the headless run (but a host without `jq` rarely reaches that line: with `CODEO_ROOT` unset, `codeo go` and `codeo done` meet `codeo-root: no installed codeo@codeo … install it or set CODEO_ROOT` first, because the plugin registry cannot be read without `jq`, and on a `<codename>-home` clone whose codename could not be read they stop even earlier, with `is not a codeo home checkout`; install `jq` and run the command again); or the headless `/codeo:init #<N> --approved` stopped before it pushed the branch: a question in `init.md`, a closed issue, another assignee or a failed script still stops it, because nobody can answer a headless run.
- **Fix.** Read the result text under the line, then run `/codeo:init #<N>` in the home clone and answer what it asks, or install `jq` and `claude`. For several branches, run `codeo issue <N> <branch>` with the one you mean.

**A `codeo go` that stopped at the card.** This applies when the project has a board.

- **Symptom.** `codeo go <N>` prints `the card of #<N> is <status>, not Ready or Backlog; nothing started`, or `could not read the card of #<N>`.
- **Cause.** `codeo go` starts only an issue whose card is in Ready, and it moves a card in Backlog, unset or off the board to Ready first. Any other column stops it, and so does a board script that fails.
- **Fix.** For the first, move the card to Backlog or Ready by hand, or run `/codeo:triage`, then run `codeo go <N>` again. For the second, read the rest of the line, and see "A card that is not Ready" below for a refused token.

**A card that is not Ready.** This applies when the project has a board.

- **Symptom.** `/codeo:init` stops and names what the board script printed for the issue: `none`, `unset` or a column before Ready.
- **Cause.** `/codeo:init` starts only an issue whose card is in the Ready column of the board named by `board.gateProject`. `none` means the issue is not on the board; `unset` means it has no status; an earlier column means nobody has said it is workable yet.
- **Fix.** Run `/codeo:triage` and choose *mark Ready* for the issue, or move the card to Ready by hand, then run `/codeo:init #<N>` again. If the script fails because the token is refused, run `gh auth refresh -s project`. If the board has no column called Ready, set `board.statuses.ready` to the column you use. In a hosted session the check prints `unavailable`; `/codeo:init` then stops and asks you to confirm that the card is Ready, and goes on only with your words, which it records in `init.md`. In a hosted session the move to In progress is not made: `board.sh` cannot reach the board there, so check the card and move it to In progress by hand.

**A `ref` write that is refused as another login's.** The `ref` verb of `github.sh` writes only a live-session signal under the caller's own login.

- **Symptom.** `ref put` or `ref delete` prints `ref <put|delete>: refs/codeo/live/<N>/<segment>/<machine> belongs to <segment>, you are <login>`, or `ref <put|delete>: only refs/codeo/live/<issue>/<login>/<machine> may be written, got <ref>`, or `ref <put|delete>: cannot tell who you are, so <ref> is not written`, and exits 1 with nothing written.
- **Cause.** A signal sits at `refs/codeo/live/<issue>/<login>/<machine>`, and the login segment must be the caller's own, matched without regard to case. The two-segment form `refs/codeo/live/<issue>/<machine>` and the one-segment branch `codeo-live/<issue>/<machine>` name no login, so neither is written, deleted or swept. A login that cannot be read is a refusal, not a guess.
- **Fix.** Write the signal as yourself: run the step as the engineer whose signal it is, with `gh auth status` showing that login. A leftover two-segment ref or one-segment branch is deleted by hand with `git push origin --delete <ref or branch>`. Another login's signal is that engineer's to delete.

**A release that needs a branch, or a claim that needs a login.**

- **Symptom.** `claim.sh --release <issue> <repo>` prints `usage: claim.sh --release <issue> <repo> <branch>` and exits 2, or a claim stops with `<login> is required (a claim never says "unknown")`.
- **Cause.** A claim is released only for the branch that holds it, so the branch is required: a release that names none could remove another engineer's claim. A claim records the login that made it, and an empty login is refused rather than recorded as `unknown`.
- **Fix.** Pass the branch (`claim.sh --release <issue> <repo> <branch>`); `/codeo:close` and `/codeo:init` do. When the login is empty, run `gh auth login`, or in a hosted session set `CODEO_GITHUB_LOGIN`.

**A lease whose holder is an email.**

- **Symptom.** `intake.sh lease take`, `release` or `release-all` refuses a lease whose `by:` holds an email address, and the lease is held by nobody.
- **Cause.** A lease written by codeo 1.0.14 or earlier, or when the login could not be resolved, records the committer's email in `by:`. An email names no login, so nobody holds the lease and it has no live-signal check.
- **Fix.** Another engineer runs `intake.sh lease steal <resource> <N> "<reason>"` once the lease's `since:` and the lease branch's tip on origin are both older than `CODEO_LEASE_STALE_SECONDS` (default 86400).

**A record with no owner.**

- **Symptom.** `lock.sh verify` prints `codeo: #<N> has no recorded owner and no assignee — run /codeo:init #<N> to record one`. `intake.sh commit` prints `<draft> names no owner: rename it to <draft>.<your login> (git mv) and run it again`.
- **Cause.** The dossier's `init.md` has no owner row and the issue has no assignee, or a `new-<slug>` draft has no dot and so no login in its name. A record that names nobody is refused, not read as the caller's.
- **Fix.** Run `/codeo:init #<N>` to record the owner, or rename the draft with `git mv new-<slug> new-<slug>.<your login>` and run the command again.

**A lease verb refused as not yours.**

- **Symptom.** `intake.sh lease take`, `release`, `steal`, `release-all` or `wait` prints `intake: #<N> is not yours to change — <reason>` and exits 1 with nothing changed. The reason is `this checkout's lock does not name #<N>` or the line `lock.sh verify` printed, such as `codeo: #<N> belongs to <owner> (claimed) — you are <login>; …`.
- **Cause.** These five verbs write lease rows, so they run only for the issue this checkout's lock names and that `lock.sh verify --no-live` passes for. In a hosted web session the login is unverified, so `verify` refuses it unless the issue's `init.md` records an override for it; these verbs are refused there until one is recorded.
- **Fix.** Run the verb in the checkout of the issue's own workflow, as its owner. To release another engineer's leases, that engineer runs `release-all`. In a hosted session, run `lock.sh verify --override "<the engineer's words>"` at the step that asked for it, which records the override in `init.md`, and run the verb again: the recorded override lets `take`, `release`, `steal`, `release-all` and `wait` pass for that login. Or release the leases from a checkout where `gh` is logged in.

**A lease record that is unreadable.**

- **Symptom.** A lease verb prints `intake: <resource>'s lease record is unreadable — nothing was changed` and exits 2, or `lease list` shows `(lease record unreadable)` beside the lease, or `unreadable` in the issue column of its table.
- **Cause.** The lease file on `codeo/intake` exists but has no `issue:` line, so codeo cannot tell whether it is held and does not treat it as free. A verb that would change leases, or a `release-all` that has to read every lease, stops until it can read them all.
- **Fix.** Look at the file with `intake.sh lease list`, then repair or remove the record on the `codeo/intake` branch by hand, with whoever pushed it, and run the verb again.

**An unverified login that `lock.sh verify` refuses.** This applies in a hosted web session.

- **Symptom.** A step stops with `codeo: <login> is not verified (hosted web session) — pass --override with the engineer's words to act as them`.
- **Cause.** `GET /user` is refused in a hosted session, so the login is only the `CODEO_GITHUB_LOGIN` the host set: it names the actor, but nothing proves it. `verify` never lets it satisfy the ownership check on its own.
- **Fix.** Ask the engineer, and run the step again with `--override "<their words>"`. The words go under `## Notes` of the issue's `init.md` as `- <date> — override: <login> over unverified: "<words>"`, and the pass counts once. A refusal that says ownership could not be checked is not lifted by it.

**agy did not run: not installed.**

- **Symptom.** A review step shows the warning `codeo: agy not run: not installed — <detail>` and asks what to do (`review.sh` exits 10).
- **Cause.** agy is not installed, or `review.agy.command` names something that is not an executable.
- **Fix.** Install agy (the dev container image does), or set `review.agy.command` to its path, then retry. A review that asked for agy alone never passes without an independent review; with `agy & claude`, or at `plan`, `issue` and `triage`, you can go on without agy. See [the second reviewer](review-engine.md#when-agy-does-not-run).

**agy did not run: not signed in.**

- **Symptom.** A review step shows the warning `codeo: agy not run: not signed in — <detail>` and asks what to do (`review.sh` exits 11).
- **Cause.** agy is installed but has no sign-in; a signed-out agy waits for one rather than failing, so the helper stops it and names the cause.
- **Fix.** Run `agy` once in a terminal (the container's shell in a container, the host otherwise), sign in there, and answer *retry*; a command typed in the session cannot finish the sign-in, because agy asks for an authorization code. The credentials are in `~/.gemini/antigravity-cli/antigravity-oauth-token`. In the dev container, `~/.gemini` is not on a volume, so a rebuild signs agy out; sign in again by running `agy` in a terminal. Elsewhere it survives where the home directory does. Or go on without agy. A review that asked for agy alone never passes without an independent review; with `agy & claude`, or at `plan`, `issue` and `triage`, you can go on without agy. See [the second reviewer](review-engine.md#when-agy-does-not-run).

**agy did not run: timed out.**

- **Symptom.** A review step shows the warning `codeo: agy not run: timed out — <detail>` and asks what to do (`review.sh` exits 12).
- **Cause.** agy did not answer within `review.agy.timeout` (600 seconds by default).
- **Fix.** Retry, or raise `review.agy.timeout`, or ask for a smaller review. Turn `repoContext` off if it is on. A review that asked for agy alone never passes without an independent review; with `agy & claude`, or at `plan`, `issue` and `triage`, you can go on without agy. See [the second reviewer](review-engine.md#when-agy-does-not-run).

**agy did not run: agy error.**

- **Symptom.** A review step shows the warning `codeo: agy not run: agy error — <detail>` and asks what to do (`review.sh` exits 13).
- **Cause.** agy itself failed, for example with a model that does not exist; the line carries agy's own message.
- **Fix.** Read the message. For a model error, set `review.agy.model` to one of the names `agy models` lists; otherwise retry. A review that asked for agy alone never passes without an independent review; with `agy & claude`, or at `plan`, `issue` and `triage`, you can go on without agy. See [the second reviewer](review-engine.md#when-agy-does-not-run).

**agy did not run: unusable output.**

- **Symptom.** A review step shows the warning `codeo: agy not run: unusable output — <detail>` and asks what to do (`review.sh` exits 14).
- **Cause.** agy answered, but not with the document the step asked for: a findings document (a summary and a findings list in the expected shape); a map of more than 30000 characters, or an empty one; a set of tests with no files, more than 20 files, a file with no path or no content, or more than 100000 bytes of content in all; or, for the wiki, a pages document with no pages, a page without a name or a string `content`, or two pages of one name; or agy ended its turn with no answer because it tried a shell command, which its plan mode denies when no one can be asked.
- **Fix.** Retry. If it repeats, try another `review.agy.model`; the answer is never treated as an empty review. A review that asked for agy alone never passes without an independent review; with `agy & claude`, or at `plan`, `issue` and `triage`, you can go on without agy. The prompts tell agy to run no shell command and name every file to read; an empty answer after that is agy's own, and a retry is the remedy. See [the second reviewer](review-engine.md#when-agy-does-not-run).

**agy did not run: refused input.**

- **Symptom.** A review step shows the warning `codeo: agy not run: refused input — <file>: <why>` (`review.sh` exits 15).
- **Cause.** A file handed to the helper is under a `.codeo` directory, is named like a dossier, or holds a dossier header line; or, with `repoContext` on, a dossier header line could not be removed from the repository copy; or, for `tests`, an input file is inside a git work tree (this repository, another one, a linked worktree or a submodule), or git could not say whether it is. Nothing was sent.
- **Fix.** A retry cannot help: the refused input is the engineer's to fix, by leaving that text out of the input, or, for `tests`, by handing the helper a copy of the file outside every git work tree. Only an unchanged context line of a `qc` diff (` # Issue #12 — init`) that looks like a dossier header is refused, for the same reason; added or removed lines are not. The choices are to go on without agy, or to review with Claude (`qc` with `agy` alone: switch to Claude or stop). See [the second reviewer](review-engine.md#when-agy-does-not-run).

**`codeo: spec tests refused — <path>: <why>`.**

- **Symptom.** After `agy tests`, `/codeo:implement` prints `codeo: spec tests refused — <path>: <why>` (`spec-tests.sh` exits 1), lands no test file and goes on without the tests: the repository is not touched, and a refusal while landing removes the files it had already copied. A refusal while staging is recorded under Notes as `agy tests not run: spec tests refused — <path>: <why>`, and the engineer is offered *retry* (starts over at the manifest) or *go on without the tests*; the answer never blocks the plan.
- **Cause.** agy's answer holds a file the helper will not write. A file is refused when its path is absolute, begins with a dash, holds a backslash or a control character, has an empty, `.` or `..` part, has a `.git` or `.codeo` part, or names `.gitattributes`, `.gitmodules` or `.gitignore`; when it matches no `paths` glob of any suite in `.codeo/config.json`, or no suite has `paths` (`<path>` is `(none)`); when the file already exists, or its path goes through a symlink or a parent that is not a directory; when it repeats or nests with another file of the answer; or when its content is empty. The whole answer is refused when it has no files, more than 20 files or more than 100000 bytes of content in all.
- **Fix.** Read the `<why>`. For `outside every suite path` or `(none)`, give the suite that should run these tests a `paths` glob that covers the file ([Configuration](configuration.md)), or say where the tests belong. For `file already exists`, move or remove the file, or ask for another path. For a path or size refusal, retry, which asks agy again with the same inputs and may answer differently, or go on without the tests; or write the tests by hand. See [the spec tests](review-engine.md#roles-beyond-review).

**The wiki step says the wiki has no repository.**

- **Symptom.** The wiki step in `/codeo:close`, or `/codeo:wiki`, stops with a line saying the wiki has no repository; `/codeo:doctor` shows `wiki: no wiki repository yet: save a first page in GitHub's wiki editor, then /codeo:wiki` when `wiki.publish` is true.
- **Cause.** GitHub creates `<repo>.wiki.git` only when a first page is saved in the wiki editor. The wiki feature must also be enabled in the repository's settings (Settings, Features, Wikis); until both are true the clone has nothing to answer it. Without https credentials GitHub also answers a wiki it will not show with a sign-in challenge (git's `could not read Username`, `Authentication failed` or an HTTP 401), which reads the same way: the wiki may exist and git may only lack credentials for it.
- **Fix.** In the repository's Wiki tab, save a first page with the editor, then run `/codeo:wiki` again; when the wiki already has pages, run `gh auth setup-git` so git has https credentials. Nothing was written, so the retry starts clean.

**The wiki step says agy did not run.**

- **Symptom.** The wiki step prints that agy did not run and no wiki page was changed.
- **Cause.** The wiki pages are written by the second reviewer, so any reason agy does not run stops the step; [When agy does not run](review-engine.md#when-agy-does-not-run) lists the causes and what to do about each.
- **Fix.** Fix the cause that page names, then run `/codeo:wiki`. The close is never failed by it: the pull request and the merge go on, and `/codeo:wiki` is the retry.

**The wiki step says agy changed something outside its scratch copy (exit 22).**

- **Symptom.** `/codeo:wiki`, or the wiki step in `/codeo:close`, prints `codeo: agy changed <what> outside its scratch copy` and nothing is published; in `/codeo:close` the close goes on.
- **Cause.** `wiki.sh fingerprint-check` found that something it fingerprints before `generate` differs afterwards: a place on the watched list in [the generated user wiki](wiki.md) (the repository, its index flags, its untracked files, the hooks git runs, the global ignore and hooks files, the `.codeo` directory, the git config, the plugin's files or the staged pages). It cannot tell agy's change from yours, so an edit, a commit, a checkout or a git config change you make in the checkout while agy runs stops the step too. The refs, the stash and `.git/config` are shared by every linked worktree of the repository, so a commit or a `push -u` in another worktree during the run does as well. A fetch moves remote-tracking refs and, when it follows a new tag, a tag, and a tag is on the list, so a fetch inside the window can stop the step as well; the live-signal beat of a web session moves only remote-tracking refs and `refs/codeo/` and does not.
- **Fix.** Do not edit the checkout while agy runs, then run `/codeo:wiki` again. When the change was not yours, look at what the line names before you rerun.

**The wiki step refuses the clone's push URL.**

- **Symptom.** `wiki.sh diff` or `publish` stops with `codeo: refusing the wiki clone <dir>: its push URL is not the wiki's (a pushInsteadOf or a push URL rewrites it)`.
- **Cause.** The push URL must equal the fetch URL, or be the same `<owner>/<name>.wiki` over `https://github.com/`, `git@github.com:` or `ssh://git@github.com/`, with or without `.git` and with the host in any case. A global `url."git@github.com:".pushInsteadOf "https://github.com/"` gives the second form and is accepted. A fetch URL that the engineer's own git configuration already points at another host is the engineer's choice and is accepted when the push URL equals it. Otherwise another host, owner, name or scheme is refused, so a push is not sent anywhere the fetch did not come from.
- **Fix.** Remove the `pushInsteadOf` or push URL that points elsewhere (`git config --global --get-regexp '^url\.'` lists them), then run `/codeo:wiki` again.

**A `qc-verdict` run that ends `startup_failure`.** This applies to a public repository whose `qc-verdict` workflow runs on `pull_request_target`. The run has no job and no log, so the check never appears on the pull request; the only reason is the annotation on the run's page. `gh api repos/<owner>/<name>/actions/policies` listing no policy confirms it. The fix is the Actions policy in `.github/actions-policies/qc-verdict.json`, which allows `pull_request_target` for `.github/workflows/qc-verdict.yml` alone: create it with the second command below, or in Settings → Actions → Policies. A pull request cannot pass `qc-verdict` until a run starts.

```
GitHub restricts `pull_request_target` on public repositories by default. To allow the event trigger, configure an Actions policy.

gh api repos/<owner>/<name>/actions/policies
gh api --method POST repos/<owner>/<name>/actions/policies --input .github/actions-policies/qc-verdict.json
```

</details>

## Checks from /codeo:doctor

`/codeo:doctor` shows a table with one row per check (✅ or ❌) and reports every failure; `doctor.sh` prints plain `ok` or `fail` lines without `--markdown`. Each entry below is one check and the fix its own message gives. Paths in the messages below are your project's own.

<details>
<summary>Checks from /codeo:doctor (26 entries)</summary>

**config.** `config.json not found at …/.codeo/config.json` means the project has no codeo state: run `/codeo:setup`. An `invalid JSON` message means the file does not parse; fix the file with `jq . .codeo/config.json`, which points at the error. A `schema … is newer than this plugin supports (1); update the plugin` message means the project was set up by a newer codeo: run the install command to get the latest release. A `config.json: missing <key>` message (`.schema`, `.repo.owner`, `.repo.name` or `.baseBranch`) means a required key is absent, and `config.json: repo.owner is still TODO-set-me` (or `repo.name`, or `baseBranch`) means `/codeo:setup` could not read it and wrote the marker: set the value in `.codeo/config.json`. Until you do, `plugin-pin`, `plugin-allow`, `codename`, `config-keys`, `gh-scopes`, `board`, `suites` and, in a project with container scripts, `containers` also fail and report `skipped: config is unusable`, and so do `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags` and `ruleset-claims`, which report `skipped: baseBranch is not set` instead only when `baseBranch` is itself `TODO-set-me` (a `baseBranch` key that is missing is `config is unusable`); `priority-labels` prints nothing, `schema` can still say `ok`, and `gh-auth`, `deps`, `overlays`, `superpowers` and, in a dev container, `image` do not read the config.

```
fail config: config.json not found at /home/you/app/.codeo/config.json
fail schema: no usable schema value
```

**schema.** `no usable schema value` follows an unreadable config; fix the config. `N is newer than this plugin supports` means the plugin is older than the project's config; run the install command.

```
fail config: config.json: schema 2 is newer than this plugin supports (1); update the plugin
fail schema: 2 is newer than this plugin supports (1)
```

**plugin-pin.** Compares the version of the running plugin (its `plugin.json`) with `plugin.ref` in `.codeo/config.json`, without the `v`. Any difference fails, and the line names both versions and what to do: when the plugin is older than the pin, the install command that fetches the pinned release; when it is newer, to move the pin forward: set `plugin.ref` in `.codeo/config.json` to the release you run; when `plugin.sha` is set, set it to the commit that release's tag points at (not to the tag) or remove it; set `ref` under `extraKnownMarketplaces.codeo.source` in `.claude/settings.json` to the release you run; and commit (see [docs/updating.md](updating.md)). A `plugin.ref` that is not `vX.Y.Z` (a branch, say) is `ok` with `cannot verify`, as is a plugin whose own version cannot be read or is not a release version (a development build such as `1.0.15-dev`); a project with no `plugin.ref` is `ok` with `not pinned`. With an unusable config the line is `skipped: config is unusable`; fix the config first.

```
fail plugin-pin: this plugin is 1.0.13 but plugin.ref pins 1.0.14; install the pinned release with: curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --version v1.0.14 (see docs/updating.md, Moving a project's pin)
```

A plugin newer than the pin says to move the pin instead:

```
fail plugin-pin: this plugin is 1.0.14 but plugin.ref pins 1.0.13; the pin is behind, so move it forward instead of downgrading: set plugin.ref to v1.0.14; when plugin.sha is set, set it to the commit v1.0.14 points at (not to the tag), or remove it; set ref under extraKnownMarketplaces.codeo.source in .claude/settings.json to v1.0.14; commit (see docs/updating.md, Moving a project's pin)
```

**plugin-allow.** The pin must be one the dev container may install: the same rule `plugins.sh` applies before it installs codeo. `plugin.repo` must be `owner/name` and listed in `plugin.allow` on `origin`'s default branch (by default that branch's own `plugin.repo`), `plugin.ref` a `vN.N.N` tag, and `plugin.sha`, when set, 40 hexadecimal characters and the commit the tag resolves to; an empty `plugin.sha` counts as unset. The default branch is the one `origin/HEAD` names, else the one origin reports when asked (`git ls-remote --symref`); `doctor` never fetches, so the copy it reads is the local `origin/<branch>`, which is stale until you run `git fetch`. The allow-list comes from that copy, so a branch may pin an older tag of an allowed repository: `plugin.sha` guards a tag that has moved, and the allow-list guards the repository. A project with no pin is `ok` with `not pinned`. `plugin.repo … is not in the allow-list on origin/<branch>` means the repository is not named there: add it to `plugin.allow` in `.codeo/config.json` and merge that change to the default branch, since a copy on a feature branch does not count. `cannot read origin/<branch>:.codeo/config.json` means the default branch has no config (a new repository before its first merge of `.codeo/`), origin names no default branch, or origin names one but the local `origin/<branch>` was never fetched: commit and push the config, then run `git fetch origin` and `git remote set-head origin <base>`. `plugin.ref <ref> is not a vN.N.N tag` means a branch name or a commit is pinned: pin a release tag. `plugin.sha is not 40 hex characters`: correct it or remove the key. `plugin.sha does not match the tag <ref> (it resolves to <sha>)` means the pin moved without its sha: set `plugin.sha` to the printed commit or remove it. With `cannot verify plugin.sha`, the tag could not be looked up (no network, or the tag is not on the repository), so the sha is not checked. With an unusable config the line is `skipped: config is unusable`; fix the config first.

```
fail plugin-allow: plugin.repo evil/codeo is not in the allow-list on origin/main
```

**codename.** The optional `codename` must be lower-case letters, digits and single hyphens between them, starting with a letter, 2 to 30 characters. Change it in `.codeo/config.json`, or remove it.

```
fail codename: "Bad Name" is not valid: lower-case letters, digits and single hyphens between them, starting with a letter, 2-30 characters
```

**config-keys.** Every key of `.codeo/config.json`, at every level, must be one codeo reads (the list is the plugin's `lib/config-keys.tsv`; the names under `board.statuses` and `labelTypes` are free). An unknown key fails, and the line says it is misspelt or written for a newer codeo; when exactly one known key is one edit away it adds `did you mean <key>?`. Several unknown keys share one line. Correct or remove the key in `.codeo/config.json`, or update the plugin if a newer codeo wrote it. With an unusable config the line is `skipped: config is unusable`; fix the config first.

```
fail config-keys: unknown key baseBrach (misspelt, or written for a newer codeo); did you mean baseBranch?
```

**gh-auth.** `gh api user failed` means `gh` is not logged in or its token was rejected: run `gh auth login`. `gh is not installed` means install `gh`.

```
fail gh-auth: gh api user failed: HTTP/2.0 401 Unauthorized
```

**gh-scopes.** Checked only when the config has a board. `the token lacks the project scope; run 'gh auth refresh -s project'`: run that command.

**board.** `not readable: <numbers>` lists the board projects in `.codeo/config.json` (`board.projects`, and `board.gateProject` when set) that `gh project view` cannot open. Correct the number or the `board.owner`, and check `gh auth status` shows the `project` scope. `project <number>: Status lacks: <names>` means the gate project's Status field has no option of that name (the gate project is `board.gateProject`; with none set, every listed project is the gate): codeo moves cards between the five names `Backlog`, `Ready`, `In progress`, `In review` and `Done` (or the names under `board.statuses`), so add the option in the project's settings or set `board.statuses.<key>` to the name the project uses. `no Status field on project <number>` and `cannot read the fields of project <number>` mean the gate project has no Status single-select field, or `gh project field-list` failed: add the field, or check the token's `project` scope. Another synced project that lacks the field or an option does not fail the row: the `ok` text notes `project <number> has no Status option <name>: board.sh set skips it` (or `has no Status field`), and `board.sh set` leaves that project's card alone.

```
fail board: not readable: 9999
```

**priority-labels.** Checked only when `issue.priority` is `true`. `missing: …; create each with: …` prints the command that creates each missing label; run them. `cannot read the repository's labels` means `gh` could not read them: check `repo` in the config and your access.

**ruleset.** `<branch> does not require: <checks>` means the base branch's ruleset or branch protection lacks a required status check codeo relies on (`tests` and `qc-verdict`, or the names in `ci.requiredChecks`): add it to the ruleset in the repository's settings. A required check must also come from the right app. `qc-verdict` must be reported by GitHub Actions (integration id 15368): `qc-verdict has integration id <id>, not 15368 (GitHub Actions)` (`<id>` is `none` when the rule names no app) means another app, or any app, could satisfy it; set its integration id to 15368. Every other required check must be pinned to some integration id: `<check> has no integration id: pin it to the app that reports it` means any status of that name would satisfy it; pin it to the app that reports it. `could not read rules for <owner>/<name>@<branch>` means the repository or branch in the config is wrong or `gh` cannot read it.

```
fail ruleset: main does not require: lint
```

**ruleset-base.** `<branch> lacks: <rules>` means the base branch's effective rules miss `pull_request`, `non_fast_forward` (force-push) or `deletion`. For this repository run `bash tools/rulesets.sh apply`, which creates or updates the four rulesets in `.github/rulesets/`; elsewhere add the same three rules to a ruleset that targets the base branch. A line that starts `could not read rules` has the cause given under **ruleset.**

```
fail ruleset-base: main lacks: pull_request, non_fast_forward, deletion
```

**ruleset-review.** `<branch> requires <n> approving review(s), code-owner review <on|off>` fails when the number is 0 or code-owner review is off. `<branch> requires code-owner review but has no CODEOWNERS file` means the base branch has no `CODEOWNERS` file in `.github`, the repository root or `docs`, so no one can be asked for the review: commit one to the base branch. `CODEOWNERS lacks an entry for <paths>` means the file has no line owning `/.github/` or `/.codeo/config.json`: without them a pull request can change the rulesets, the workflows or the plugin pin with no code owner asked, so add a line `/.github/ @<owner>` and `/.codeo/config.json @<owner>`. The check reads the file the way GitHub does: `/.codeo/config.json` is owned when the last line whose pattern matches it names an owner, and `/.github/` counts as owned only when three files are: `.github/CODEOWNERS`, a file directly in `.github/` and a file under `.github/workflows/`. For each of them the last matching line decides, so a later line that matches the path but names no owner removes the ownership an earlier line gave it, and a line owning one file or one subdirectory of `.github/` (`/.github/CODEOWNERS @a`, say, or `.github/* @a`) does not own the directory. A pattern is matched like a gitignore pattern: a leading or inner `/` anchors it to the repository root, a trailing `/` names a directory and everything under it, `*` stays inside one path segment, `**` crosses segments, `?` is one character other than `/`, and a pattern with no `/` matches at any depth. A line owns the path when its pattern matches and it is followed by at least one owner (a field with `@`); comments and blank lines are ignored. `could not read <file> of <owner>/<name>@<branch>: <cause>` means the read of a `CODEOWNERS` location failed with anything but "not found" (a rate limit or a permission error, say), and the line names the cause; only a 404 means the file is absent there. `cannot read the content of <file>` means the API answered with something that is not the file's text. The base branch must require at least one approving review and code-owner review, and `.github/CODEOWNERS` must name the paths that decide what ships. For this repository run `bash tools/rulesets.sh apply` (with `.github/CODEOWNERS` already on the default branch) and `bash tools/rulesets.sh check`; elsewhere set both options on the base branch's pull-request rule. With a single collaborator the owner cannot approve their own pull request, so give the repository admin role a `pull_request`-mode bypass on that rule, as `.github/rulesets/default-branch.json` does, or the owner is locked out.

```
fail ruleset-review: main requires 0 approving review(s), code-owner review off
```

**ruleset-bypass.** `<ruleset> lets <actor type> <id> bypass <mode>: set bypass_mode to pull_request` means an actor may skip the base branch's rules without a pull request (`<mode>` is `always` or `exempt`, and both are flagged): change the bypass mode of that actor to `pull_request`, or remove it (`bash tools/rulesets.sh apply` does it for this repository). A ruleset counts when it is an active branch ruleset, an `include` pattern matches the base branch and no `exclude` pattern does. A pattern is `~ALL` (every ref), `~DEFAULT_BRANCH` (the base branch only), or a name in which `*` stands for any characters except `/`, `**` for any characters including `/`, and `?` for one character except `/`; every other character is literal, and the whole ref name must match. Doctor recognises only these patterns, so a ruleset written with `[...]` classes or `**/` is not matched by it. Every page of the repository's rulesets is read. `no active ruleset targets <branch>` means no active branch ruleset covers the base branch: apply the rulesets. The line is `ok` with `cannot verify, bypass actors are visible to repository admins only` when the token is not an admin's, and then the check proves nothing: run doctor as an admin. A line that starts `could not read` means `gh` could not read the repository's rulesets: check your access.

```
fail ruleset-bypass: default branch: PR only, no force-push, no delete lets RepositoryRole 5 bypass always: set bypass_mode to pull_request
```

**ruleset-branches.** `no active ruleset blocks deletion and force-push on: <prefixes>` means a branch prefix codeo cuts (`chore/**` and one per `labelTypes` value: `feat/**`, `fix/**` and `docs/**` by default; the types are read from `labelTypes` as exact strings) is not covered by an active branch ruleset with both the `deletion` and `non_fast_forward` rules, so anyone with push access can rewrite or delete an issue branch. A ruleset applies to a ref when one of its `include` patterns matches the ref and none of its `exclude` patterns does (an empty or missing `include` applies to nothing). A pattern is `~ALL` (every ref), `~DEFAULT_BRANCH` (the base branch only), or a name in which `*` stands for any characters except `/`, `**` for any characters including `/`, and `?` for one character except `/`; every other character is literal, and the whole ref name must match. Doctor recognises only these patterns, so a ruleset written with `[...]` classes or `**/` is not matched by it. For this repository run `bash tools/rulesets.sh apply`; elsewhere add a branch ruleset for those prefixes. Doctor judges the one-level branch names codeo cuts, so a live include of `refs/heads/feat/*` satisfies doctor, while `bash tools/rulesets.sh check` compares against the file's `feat/**` and reports the narrower include as differing.

```
fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/** docs/** feat/** fix/**
```

**ruleset-tags.** Judged only when `plugin.repo` names this repository (compared without regard to case), the one that publishes the `v*` tags the pin names; with no `plugin.repo`, or one that names another repository, the line is `ok` with `not checked`, even when the rulesets cannot be read. Where it is judged, a line that starts `could not read` has the cause given under **ruleset-bypass.**, and `no active tag ruleset restricts creation, update and deletion of v* tags` means no active tag ruleset applies to `v*` tags (matched as `refs/tags/v0.0.0`, by the rule given under **ruleset-bypass.**) with the `creation`, `update` and `deletion` rules, so anyone with push access can create, move or delete a release tag, and the release pin (`plugin.ref`, `plugin.sha`) can be made to point at other code. For this repository run `bash tools/rulesets.sh apply`; elsewhere add a tag ruleset on `v*` with those three rules.

```
fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags
```

**ruleset-claims.** `<ruleset> blocks <prefixes>: it covers them with creation, update, deletion, non_fast_forward or required_signatures` (`<prefixes>` is `codeo-claim/**`, `codeo-live/**` or both: the ones the ruleset covers) means an active branch ruleset applies to the branches codeo writes itself, so its claim (`codeo-claim/<N>`, a create-only push) or its live-session signal (`codeo-live/<N>/…`, which it force-pushes and deletes) is refused, and a second engineer can start the same issue or a finished session's signal is left behind. A ruleset counts when it is an active branch ruleset, has one of those five rules (`required_signatures` refuses the unsigned commits codeo's claim and signal pushes carry; `pull_request` alone blocks nothing, since those pushes open no pull request), and applies to a claim or signal branch: a ruleset applies to a ref when one of its `include` patterns matches the ref and none of its `exclude` patterns does (an empty or missing `include` applies to nothing). A pattern is `~ALL` (every ref), `~DEFAULT_BRANCH` (the base branch only), or a name in which `*` stands for any characters except `/`, `**` for any characters including `/`, and `?` for one character except `/`; every other character is literal, and the whole ref name must match. Doctor recognises only these patterns, so a ruleset written with `[...]` classes or `**/` is not matched by it. A ruleset's bypass actors are not judged, so a match fails even if you can bypass it. Narrow the ruleset's `include` to the prefixes it is meant for (`feat/**`, `fix/**` and the like), or add `codeo-claim/**` and `codeo-live/**` to its `exclude`. A line that starts `could not read` has the cause given under **ruleset-bypass.**

```
fail ruleset-claims: protect-all blocks codeo-claim/** and codeo-live/**: it covers them with creation, update, deletion, non_fast_forward or required_signatures
```

**suites.** `not installed or unset: <suite>:<command>` means a suite's `build` or `test` command does not resolve on this machine: install the tool, or correct the command in `.codeo/config.json`.

```
fail suites: not installed or unset: api:make api:pytest
```

**tools.** Printed only in a dev container, and only when `.codeo/config.json` lists `tools`; on a host, in an sbx sandbox, with no list or an empty one, or with an unusable config it prints nothing. It checks that each command name resolves with `command -v`, and does not check versions. `not installed in this container: <names>; add each to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools in .codeo/config.json` means the project lists a command the container lacks: install it in the Project toolchain section of `.devcontainer/Dockerfile` and rebuild the container, or remove the name from `tools` if the project does not need it. `tools must be a list of command names, found <type>` means `tools` is not a list, and `tools must be a list of command names; not a command name: <entry>` means an entry is empty, is not a string, or holds whitespace or a `/`; the first such entry is shown as JSON (`not a command name: ""` for an empty one), and a name with an embedded newline is one entry, so it is reported as not a command name rather than read as two names. Write each as a bare command name such as `shellcheck`. When every name resolves the line is `ok tools: <N> declared, all resolve`. The start script reports the same gap as a TODO when the container starts.

```
fail tools: not installed in this container: shellcheck; add each to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools in .codeo/config.json
```

**deps.** `missing: …` names a tool `codeo` needs that is not installed (`jq`, `git`, or `bash>=4.3` with the version found): install it with your package manager.

**overlays.** Each `## <name>` heading in `.codeo/overlays/<skill>.md` must be an extension point of that skill, spelled `## <point>` with one space after the hashes, and used once. The message names the file, the heading and the points the skill has; rename or delete the section. `docs/extension-points.md` lists them. Two more failures: `<file>: no extension points for skill <skill>` means the file is named for a skill that has none (`setup`, `doctor` and `meta` have none, as does any name that is not a skill): rename the file to a skill that has them, or delete it. `extension-point registry not readable: <path>` means the plugin's own list of extension points cannot be read at that path (the plugin's `lib/extension-points.tsv`).

**superpowers.** `not installed; install it with: claude plugin install superpowers@superpowers-marketplace`: run that command (or the install command, which installs it). A `cannot verify` result is `ok`: the file `claude` keeps of installed plugins was not readable.

```
fail superpowers: not installed; install it with: claude plugin install superpowers@superpowers-marketplace
```

**agy.** Printed only when the configured command (`review.agy.command`, default `agy`) is found or any `review.agy.*` key is set, and always `ok`: it never fails. The line reads `installed` or `not found`, then `sign-in yes`, `sign-in no` or `sign-in not verified (checked on first use)`, then `model <name>` or `model default`. `not found` with the keys set means the second reviewer cannot run until the command is installed or `review.agy.command` names it. `sign-in no` means `agy usage` reported no sign-in: run `agy` once in a terminal to sign in. `sign-in not verified` means the probe timed out or could not run; it is checked again on first use. The checks use `timeout`, or `gtimeout` when `timeout` is absent, and run without a bound when neither is installed. A model whose name contains `claude`, `opus`, `sonnet` or `haiku` adds `; warning: the model is a Claude model, which defeats an independent review`: set `review.agy.model` to another model. See [the second reviewer](review-engine.md).

**wiki.** Printed only when `wiki.publish` is `true`, and always `ok`: it never fails. It asks `wiki.sh status` whether the project's wiki repository answers, and the line reads `reachable`, `no wiki repository yet: save a first page in GitHub's wiki editor, then /codeo:wiki`, ``no wiki found, or not reachable without credentials — save a first page, or run `gh auth setup-git` `` (git's `could not read Username`, `Authentication failed` or an HTTP 401) or `not verified (checked on first use)`. `reachable` needs nothing. `no wiki repository yet` means GitHub has not created `<repo>.wiki.git`: save a first page in the repository's Wiki tab (the wiki feature must be on in the repository's settings), then run `/codeo:wiki`; git's own `Repository not found` from `git ls-remote` of the wiki URL reads this way, and GitHub answers it for a private wiki the credentials cannot see as well as for a wiki that does not exist. `no wiki found, or not reachable without credentials` is the other case: git has no https credentials for the wiki, so the wiki may exist; save a first page if it does not, or run ``gh auth setup-git`` to give git https credentials; any other failure (a network failure, a time-out) is `not verified`. `not verified` means the check timed out or could not run; it is made again on first use. See [the generated user wiki](wiki.md).

**containers.** Printed only when the project has `.devcontainer/codeo-container.sh` or `.sbx/codeo-sandbox.sh`. It fails for any of these causes, and reports every one that applies. `older than the plugin's templates or missing: <files>; refresh with: bash <plugin>/scripts/containers.sh --force` means a managed container script is older than the plugin's template or is missing: run that command (the message prints the plugin's folder in place of `<plugin>`). `locally edited: <files>` means a managed script has the plugin's revision but other content: review its diff before you refresh, since `--force` overwrites it. A script newer than the plugin's template does not fail: the line is `ok` with the note `newer than this plugin's templates: <files>; the plugin is behind the project, so set plugin.ref …`, and the fix is a newer `plugin.ref` and plugin, never `--force`, which refuses a newer file (the line names no `--force` command while one is newer). `the container scripts are present but .codeo/config.json has no plugin.repo and plugin.ref, so the container cannot install codeo; set them (see docs/container-templates.md …)` means the container has no pin to install codeo from: run `/codeo:setup --containers`, or set both `plugin.repo` and `plugin.ref` in `.codeo/config.json` by hand. The last cause is a config the templates cannot be rendered from (a missing or invalid `codename`, `TODO-set-me` in the repository or base branch, a malformed owner or name): the line is the first line of `containers.sh`'s refusal, for example `fail containers: codeo: config.json has no codename: run /codeo:setup --containers …`, and it names its own fix; fix the config key it names, then rerun. With an unusable config the line is `skipped: config is unusable`; fix the config first. When the wizard run through `curl | bash` prints the `refresh with:` line, the path in it is the temporary clone the wizard ran from, which is gone afterwards: run `containers.sh --force` from the installed plugin's folder instead.

```
fail containers: older than the plugin's templates or missing: .devcontainer/codeo-container.sh; refresh with: bash /home/you/.claude/plugins/codeo/scripts/containers.sh --force (it overwrites a locally edited file, so review its diff first)
```

**image.** Printed only inside a dev container (not a sandbox) whose clone has `.devcontainer/scripts/image-check.sh`; it compares the Dockerfile the container's image was built from with the Dockerfile in the clone. `ok image: the Dockerfile matches the image's (<hash>, built from <commit>)` means they are the same. `fail image: the image was built from a different Dockerfile than this clone's (image <hash>, built from <commit>; clone <hash>): rebuild it with …` means the Dockerfile changed after the image was built, or the image was built from another one (a stale remote branch, for example): run the command the message names, `codeo home --rebuild` in the home container or `codeo issue <N> --container --rebuild` in an issue container, on the host. It builds from the host's source, not from the container's clone (see [which Dockerfile a build uses](../.devcontainer/README.md#which-dockerfile-a-build-uses)), so when the Dockerfile was changed in the container, push the change first, and when the row still fails after a rebuild, the host checkout or the remote branch does not hold the clone's Dockerfile. `ok image: cannot verify, the image records no Dockerfile hash …` means a launcher built an image that carries no record, or the fetch of a remote build failed or its export held no Dockerfile: nothing is wrong that the check can see, and a rebuild adds the record; an engine that cannot export a build context gives every remote build no hash, so the row reads `cannot verify` there and cannot report a mismatch, while a build from a local checkout or `CODEO_CONTEXT` records the hash. `ok image: cannot verify, this image was not built by codeo-container.sh` means VS Code built the image, so there is no record to compare: after a Dockerfile change, run **Dev Containers: Rebuild Container**. The container's start script lists the same mismatch and unverifiable messages as a TODO. See [what the image records](../.devcontainer/README.md#what-the-image-records).

```
fail image: the image was built from a different Dockerfile than this clone's (image 9be1a7c04d52, built from 3f9c2ab41d07; clone 41d0e7a2c5b8): rebuild it with codeo home --rebuild
```

</details>

## Installing and the pin

<details>
<summary>Installing and the pin (3 entries)</summary>

**`its source doesn't match its extraKnownMarketplaces entry`.** Adding the codeo marketplace at a second tag by hand fails, because the marketplace is already added at the first:

```
$ claude plugin marketplace add kbajpai/codeo@v1.0.14
Adding marketplace…✘ Failed to add marketplace: Cannot add marketplace "codeo": its source doesn't match its extraKnownMarketplaces entry in user or managed settings; add it from the source that entry lists, or change the entry.
```

Run the install command instead, which removes the marketplace and adds it at the tag you ask for (the latest, or the one after `--version`).

**A hand-edited `ref` does not take effect.** After you edit `ref` under `extraKnownMarketplaces.codeo.source` in a project's `.claude/settings.json`, `install.sh --scope project` still installs what the machine's codeo marketplace holds: the installer reads the machine's pin, not the project's file. Run `claude plugin marketplace remove codeo` first (from outside any project, to leave every project's settings file alone; it drops codeo from every project on the machine, so restore each as in [Restoring a project or local install](updating.md#restoring-a-project-or-local-install)), then `install.sh --scope project` in the project. The install rewrites `ref` to the latest release; to keep an older one, run `install.sh --scope project --version <tag>` instead.

**`plugins: refusing <repo>@<ref>: <reason>`.** The dev container installs codeo only from the pin the default branch allows, and prints this line and installs nothing otherwise. The reason is one of: `plugin.repo must be owner/name`; `<repo> is not in plugin.allow on the default branch` (add it there and merge, as under **plugin-allow.**); `plugin.ref must be a vN.N.N tag` (a branch name or a commit is pinned: pin a release tag); `the tag <ref> does not resolve to plugin.sha` (the tag moved or `plugin.sha` is wrong: check the release and correct `plugin.sha`); `the tag <ref> could not be looked up` (network or the repository is unreachable: fix it and run the script again); `the default branch could not be fetched` (network or `origin` is wrong: fix it and run the script again); `the default branch's .codeo/config.json could not be read` (the default branch has no config yet). A codeo that is already installed stays.

</details>
