# Issue #268 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/268 |
| Branch | `feat/268-run-issue-containers-pool-macos` |
| Updated | 2026-12-05 |

## Where this stands

Round 1, finished. Q1-Q5 answered, the plan is approved and written at `docs/plans/2026-12-05-host-pool-268.md` (unstaged for the engineer to commit). Next: `/codeo:implement`.

## Questions

### Q1 — Where is the pool configured, and is the machine that runs the home container one of its hosts?

**Why it matters:** it decides what the "one place" is, which command writes it, and whether the pool is the same for every engineer. A host entry is a name, an SSH user, an address and a port, plus that host's SSH host key. Those are personal (your user name, your machines), and the home container reads its connection settings only from the read-only volume `codeo-serve-<owner>`, which is filled from the machine that runs the home container (the "home machine" below).

**Options:**
- *A — a file on the home machine, pushed to the volume* (recommended): `~/codeo/pool.conf` on the home machine, one line per host, edited by a command (`codeo serve add <name> <user>@<address>[:<port>]`, `codeo serve remove <name>`, `codeo serve hosts`). Each change rewrites the volume, so the home container sees the pool without a rebuild. The home machine is in the pool only when you add it (`codeo serve install` there, as today, adds it under the name `local`), so a laptop that only runs the home container need not run issue containers. Per engineer; nothing is committed to the repository.
- *B — in the repository* (`.codeo/config.json`, a `pool` list): one pool for everyone who clones the project. The host keys and each engineer's user name still have to live outside it, so it becomes two places, and a public repository would publish machine addresses.
- *C — a file you edit by hand on the volume:* no new command, but the volume is root-owned and read-only in the home container, so every edit is a `docker run` line.

**Answer:**
Go with the recommendation: A, a per-engineer `~/codeo/pool.conf` on the home machine, written to the volume by `codeo serve add|remove|hosts`; the home machine is in the pool only when added, as `local` (engineer, 2026-12-05: "Go with your picks").

### Q2 — How does the home container authenticate to each host: one key for the whole pool, or one key per host?

**Why it matters:** #267 makes the key pair on the host and hands the private half to the home container on the same machine. With hosts on other machines the private key has to be made on the home machine and only the public half sent out, and it decides what `codeo serve install` does on a remote host and what a stolen key can reach. In both options the remote host's `authorized_keys` line is #267's, unchanged: `restrict`, the forced command `codeo-serve.sh request`, the same three requests.

**Options:**
- *A — one key pair for the pool, made on the home machine* (recommended): `codeo serve add` (Q1) connects to the new host with your own SSH login, runs `codeo serve install --key <public key>` there (which adds the forced-command line for that key and writes `serve.conf`), reads back that host's SSH host key, and records both in the pool. The private key never leaves the home machine's volume. A stolen key can send `start`, `status` and `ping` to every host in the pool, which is what the home container can do anyway.
- *B — one key pair per host:* the same flow with a new key for each `add`. A leaked key reaches one host, and removing a host retires its key. Costs one more file per host on the volume and a key choice in the client; I see little gain, since all the keys sit on the same volume.
- *C — you copy keys by hand:* `codeo serve install` on each host prints a public key or takes one as an argument and you carry it across yourself. No SSH login from the home machine to the hosts is needed at setup, but every host is three manual steps.

A and B need your own SSH login from the home machine to each host at setup time. Say so if some host allows only the restricted key.

**Answer:**
Go with the recommendation: A, one key pair for the pool, made on the home machine; `codeo serve add` installs the public half over the engineer's own SSH login (engineer, 2026-12-05: "Go with your picks").

### Q3 — How do `codeo shell`, `codeo rm` and `codeo done <N>` act on the host that holds the container?

**Why it matters:** these run on a host with your own identity, and today they call that machine's `docker`. The restricted key cannot do this work (it has no terminal and runs only the three requests), and I would keep it that way. So these commands need your own SSH login to the holding host, and the question is what runs there.

**Options:**
- *A — run `codeo` on the holding host over SSH* (recommended): `codeo shell 42` on the home machine looks up the holder and, when it is another machine, runs `ssh -t <user>@<host> codeo shell 42` (and `rm`, with its flags) with your own login. Every check `codeo rm` makes today (unsaved work, the owner, the volume) runs unchanged, next to the container. `codeo done` proves the issue finished in the home clone as today, runs the removal on the holder, then records it as today. Each pool host already has `codeo` (it is what installs the service).
- *B — point the local `docker` at the holder* (`DOCKER_HOST=ssh://<user>@<host>`): no `codeo` call on the remote, but the home machine then needs a Docker CLI even when it runs no containers of its own, every `docker` call in `rm`'s check becomes a round trip, and `codeo shell` skips the remote `codeo-container.sh`.
- *C — new requests on the restricted key* (`rm <N>`): the home container could then remove containers. I advise against it: it widens what a stolen key can do from "start" to "destroy", and `shell` cannot work this way at all.

**And where is the holder recorded?** I propose the issue's tracking comment, which both the home container and every host can already read and write through `gh`: its `Host` column is filled with the pool name of the host that created the container (today it holds that machine's `hostname`). When the comment is missing or names no live container, `codeo` asks each pool host `status <N>` and uses the one that answers `running` or `stopped`. The alternative is a file on the home machine, which the home container (where the start is made) cannot write. Say if you want the file instead.

**Answer:**
Go with the recommendation: A, run `codeo` on the holding host over SSH with the engineer's own login; the holder is recorded in the issue's tracking comment (its `Host` column), falling back to asking each pool host `status <N>` (engineer, 2026-12-05: "Go with your picks").

### Q4 — Which real machines can prove "runs on macOS and WSL2", and how is Docker set up on them?

**Why it matters:** the test suite stubs `ssh`, `docker` and `uname`, so it proves the logic, not a real Mac. #267 ended with a live test on your Linux host (`tests/serve-live.sh`). For this issue I would extend that script and add one task per platform that you run on that machine. Three things I cannot see from here change what the plan has to build:

1. **Which of the three you have to test on.** A platform with no machine is proved by the stubbed tests only, and the documentation says "not verified on a real host", as the keychain check says today.
2. **WSL2: where Docker runs.** With the engine installed inside the distribution, `host.docker.internal` and the distribution's `sshd` behave as on Linux. With Docker Desktop and WSL integration, containers reach the Windows side, not the distribution, and other machines reach the distribution's `sshd` only with mirrored networking or a port proxy. Which do you use, and should the plan support both or name one?
3. **macOS: Docker Desktop, OrbStack or Colima.** Under `sshd` on a Mac the login keychain is locked, so Docker Desktop's credential helper fails an image build (the README's "keychain over SSH" section). My plan is to give the service a Docker configuration of its own with no credential helper, so public images pull without the keychain; a private base image would still need an unlock. That is unverified until it runs on a Mac.

**Options for 1:** *all three, live* · *Linux and one other, the rest stubbed and documented as unverified* · *stubs only for macOS and WSL2*.

**Answer:**
Go with my picks (engineer, 2026-12-05: "Go with your picks"); the engineer gave no machine list, so these are mine: Linux is proved live; macOS and WSL2 are proved by the stubbed tests plus `tests/serve-live.sh`, extended and run by the engineer where a machine exists, and documented as unverified until it has run there. WSL2 supported with the engine installed inside the distribution; Docker Desktop's WSL integration is documented as not supported. macOS: the service gets a Docker configuration of its own with no credential helper; Docker Desktop, OrbStack and Colima are all accepted.

### Q5 — One pull request, or two?

**Why it matters:** the work has two parts that do not depend on each other. Part one makes the single-host service run on macOS and WSL2 (acceptance 4): portable shell in `codeo-serve.sh`, the `PATH` and keychain under a Mac's `sshd`, the install checks. Part two is the pool (acceptance 1-3): the pool file, enrolling hosts, rotation and health, the holder record, and the three commands. #267 was one pull request of about 4,000 lines; this is likely as large.

**Options:**
- *One pull request, portability tasks first* (recommended): the issue stays one unit of work and one QC pass; the plan orders the tasks so the first half is reviewable alone.
- *Two:* I file the portability half as its own issue through `/codeo:issue` and this plan keeps the pool. Smaller reviews, but #268's fourth criterion moves to the new issue and the pool cannot be tried on a Mac until it merges.

**Answer:**
Go with the recommendation: one pull request, portability tasks first (engineer, 2026-12-05: "Go with your picks").

## Notes

**Calls I made, each open to correction in an answer:**

- **Rotation.** A cursor file kept by the home container (on its `/workspaces` volume, outside the clone) names the host used last. A start takes the pool in order from the next entry, sends `ping` to each (5 seconds), and starts on the first that answers. Each host that did not answer is reported on one line, `home-launch: skipped <name>: did not answer`. With none answering, the exit is 3 and init prints the manual commands, as today.
- **A failed start is not retried on the next host.** A host that answered `ping` and then refused or failed the `start` ends the request with its reason, as today: a half-made container on one host and a second on another is worse than a failure.
- **One container per issue across the pool.** Before a start, the holder lookup (Q3) runs; an issue already held on any reachable host is refused with that host's name.
- **Only the home container's start rotates.** `codeo issue <N>` and `codeo go <N>` typed on a host keep starting on that host. `codeo list` stays local too. Say if either should use the pool.
- **A pool of one is #267.** With no pool file, the existing `client.conf` is read as a single host named `local`, so an installed service keeps working with no migration step.
- **The request grammar does not change.** `start <N> <branch>`, `status <N>`, `ping`; the client chooses the host, so the service never learns about the pool.
- **Portability, found while reading:** `codeo-serve.sh` uses `tail --pid`, which the `tail` on macOS does not have; under `sshd` the forced command gets `/bin/bash` (3.2 on a Mac) and a `PATH` without `/usr/local/bin` or `/opt/homebrew/bin`, so `docker`, `git` and `gh` may not resolve; and `install` refuses anything but `uname -s` = `Linux`. The plan makes the script pass the bash 3.2 scan in `tests/cmd-mode.test.sh`, records the directories of `docker`, `git` and `gh` at install and puts them on the request's `PATH`, and accepts `Darwin`. WSL2 already reports `Linux`.
- **No shell question.** The tasks you run on your own machines are single commands of the form `bash tests/serve-live.sh <word>`, which bash, zsh and PowerShell pass through unchanged.
- **Other workflows in flight.** `inflight.sh` lists one: #194 (`feat/194-make-codeo-safe-several-engineers`, kbajpai, step `init`). It has no footprint and no changed files yet, so there is nothing to compare; that is not the same as no overlap. `overlap.sh` runs again when this plan's footprint is written down.
- **Configuration:** no invariants document, no shared environment, no `wiki` module. Suite `shell` (`bash tests/run.sh [pattern]`). No plan overlays for shape, proof or documentation rules.

## Outcome

**Plan:** `docs/plans/2026-12-05-host-pool-268.md` — a plan under `docs/plans/` (twelve tasks, one pull request, portability tasks first); the protocol, pool and per-platform setup are documented in `.devcontainer/README.md`, so no separate reference doc. Approved by the engineer on 2026-12-05, left unstaged.

**Decisions (Q1-Q5, all the recommendations or my picks):** the pool is `~/codeo/pool.conf` on the home machine, written to the `codeo-serve-<owner>` volume by `codeo serve add|remove|hosts`; one key pair for the pool, its public half installed on each host over the engineer's own SSH login; #267's request grammar and restricted key unchanged; `home-launch.sh` asks every host `status <N>`, refuses when one holds the issue, starts on the next healthy host after a cursor and reports skipped hosts; the holder is recorded in the tracking comment's `Host` column and `codeo shell/rm/done` run `codeo` on it over the engineer's own login; Linux proved live, macOS and WSL2 by stubs plus `tests/serve-live.sh` run by the engineer (documented as unverified until run); WSL2 means an engine inside the distribution.

**Rejected:** the pool in the repository's config, a hand-edited volume, a key per host, hand-carried keys, `DOCKER_HOST=ssh://`, a `rm` request on the restricted key, retrying a failed start on the next host, splitting into two issues.

**Documentation the plan changes:** `.devcontainer/README.md`, `.devcontainer/codeo.1` and `codeo help serve`, `docs/first-workflow.md`, `docs/troubleshooting.md`, `docs/updating.md`, `docs/container-templates.md`, the init overlay and its template, `changelog.d/268.md`. Task 12 runs on the engineer's host and is last. No task needs a lease; no invariants document is configured.

**Intake questions resolved:** how the home container authenticates to each host (Q2).

**Overlap:** #194 is at `init` with no footprint; `overlap.sh` printed nothing. No exclusive resource is named, so no lock was taken.

### Footprint

```
files:      .devcontainer/codeo-serve.sh, .devcontainer/scripts/home-launch.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo-track.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, .codeo/overlays/init.md, templates/containers/**, templates/containers.manifest, scripts/containers.sh, tools/release.sh, tests/serve-portable.test.sh, tests/codeo-pool.test.sh, tests/track-holder.test.sh, tests/serve.test.sh, tests/home-launch.test.sh, tests/host-launch.test.sh, tests/codeo-command.test.sh, tests/completion.test.sh, tests/codeo-help.test.sh, tests/containers.test.sh, tests/release.test.sh, tests/init-overlay.test.sh, tests/serve-live.sh, docs/first-workflow.md, docs/troubleshooting.md, docs/updating.md, docs/container-templates.md, docs/plans/2026-12-05-host-pool-268.md, changelog.d/268.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-05 — Q1-Q5 raised · cost: codeo 1.0.14 · 2m · fable-5-2 115k in + 1M cached / 6k out
- 2026-12-05 — Q1-Q5 answered, plan drafted at .codeo/268/plan-draft.md, awaiting approval · cost: codeo 1.0.14 · 73m · fable-5-2 130k in + 1.4M cached / 14k out · sonnet-5-5 144k in + 653k cached / 30k out
- 2026-12-05 — planned: docs/plans/2026-12-05-host-pool-268.md · cost: codeo 1.0.14 · 74m · fable-5-2 130k in + 1.4M cached / 14k out · sonnet-5-5 167k in + 1.4M cached / 33k out
