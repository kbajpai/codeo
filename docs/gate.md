# The local merge queue

[README](../README.md)

> **Status:** current. `codeo gate` is the optional local merge queue: this page is the authority on its settings, its exit codes, what it does on a pull request, and what it trusts.

`codeo gate` turns one machine of yours, the gatekeeper, into a serialized merge queue. For one pull request at a time it makes a fresh trial merge with `origin/main`, runs the checks on it, optionally runs the tests on a Mac too and asks agy for a review, and then merges the pull request with a squash. It never pushes to `origin`; every GitHub write goes through `gh`.

## Contents

| Section | What it covers |
|---|---|
| [What it is and why](#what-it-is-and-why) | The private-repository cost and the serialized trial merge |
| [Requirements](#requirements) | The gatekeeper and the optional Mac |
| [Setting it up](#setting-it-up) | `gate.mode`, the keys, `codeo gate status`, the doctor row |
| [Running it](#running-it) | Each subcommand, the exit codes, what each outcome does on the pull request |
| [What runs from where](#what-runs-from-where) | Which copy of each script runs, and who may queue a pull request |
| [The Mac](#the-mac) | What is sent, what counts as infrastructure |
| [The agy review](#the-agy-review) | The standing consent |
| [The queue](#the-queue) | Order, head-of-line blocking |
| [Running it under systemd](#running-it-under-systemd) | A `.service` and a `.timer` for `codeo gate next` |
| [Turning off the GitHub workflows](#turning-off-the-github-workflows) | Not done by the gate |
| [First run](#first-run) | What has been run on real hardware, and what has not |

## What it is and why

On a private repository on GitHub Free, Actions minutes are limited and a branch ruleset is not available, so nothing keeps `main` green. The gate does that work on your own hardware, at no minutes cost. It serializes: a run takes a lock, so within one clone two pull requests are never validated against the same `origin/main` at once (the lock lives under that clone's git directory, so two clones, or two machines, are not serialized, and the final re-check before the merge only narrows that window), and each is merged only after it has been tried on a merge with the `origin/main` it will land on.

```mermaid
flowchart TD
  A["gate.sh run N"] --> B{"gate.mode local, or --dry-run?"}
  B -- no --> X2["exit 2"]
  B -- yes --> C{"flock -n"}
  C -- busy --> X75["exit 75"]
  C -- held --> D["gh pr view; trust check"]
  D -- refused --> X2
  D --> E["fetch origin main and the PR head; two worktrees; trial merge"]
  E -- conflict --> F["exit 1: label off, comment"]
  E --> G["qc-verdict (main copy), containers --check, shellcheck: first failure stops"]
  G -- fail --> F
  G --> H["tests/run.sh  ||  Mac: bundle over ssh, tests/mac-check.sh"]
  H --> I["agy review if gate.prReview is not off"]
  I -- fail --> F
  I --> J{"head or origin/main moved?"}
  J -- yes --> X3["exit 3: label kept"]
  J -- no --> K["gh pr merge --squash --delete-branch --match-head-commit"]
  K --> L["proof comment; exit 0"]
```

The queue is not a merge lock on GitHub. The trial merge and the squash merge are the same tree only while `origin/main` and the pull request head are unchanged, so the run re-fetches `origin/main` and re-reads the head immediately before merging and exits 3 if either moved. `--match-head-commit` pins only the pull request head: GitHub offers no way to pin the base, so `origin/main` moving between that final re-check and GitHub performing the squash is not caught, and that short window is accepted. A person merging by hand bypasses the queue, and with `gate.mode: "local"` the doctor reads no rulesets, so nothing server-side protects the base branch.

## Requirements

The gatekeeper is a Linux machine with:

- `flock` and `setsid` (util-linux; Linux only); `setsid` must support `--wait` (util-linux 2.24 or later), and the gate refuses to run with exit 2 when `setsid --wait true` fails,
- `git`, `gh` (logged in as someone who may merge) and `jq`,
- `shellcheck` (a missing one is infrastructure, exit 4, and so is one whose version differs from the one `tools/shellcheck.sh --pin` prints in the trial tree, newer or older: exit 4, the label is kept, no comment, and `/codeo:doctor` reports it on its `gate` row; a tree without `tools/shellcheck.sh`, or one that prints no pin, is not checked; the gate never installs or upgrades it; the gatekeeper checks for it itself, so a `tools/shellcheck.sh` that exits 2 in the trial tree, for example over a tracked script shellcheck cannot open, is a failure of the pull request),
- `tar` and `ssh`, only when `gate.macMode` is not `off` (the gate refuses to run with exit 2 without `tar`), and `timeout` or `gtimeout`, optional there; `/codeo:doctor` probes the same tools and `setsid --wait true`.

The Mac, only if you use one, needs `git`, `jq`, bash 4.3 or later (Homebrew: `brew install bash`) and an SSH key the gatekeeper can log in with. It holds no GitHub credential and keeps no state.

## Setting it up

Put the keys in `.codeo/config.json` under `gate` (the full table is in [Configuration](configuration.md)):

```json
{ "gate": { "mode": "local", "macHost": "mini", "macMode": "advisory", "prReview": "off", "queueLabel": "ready-to-merge" } }
```

- `gate.mode`: `github` (the default) or `local`. `run` (without `--dry-run`), `next` and `watch` refuse with exit 2 unless it is `local`; `--dry-run`, `status` and `settings` always work.
- `gate.macHost`, `gate.macMode` (`off`, `advisory`, `required`; the default is `required` when a Mac host is set and `off` otherwise), `gate.prReview` (`off`, `advisory`, `required`), `gate.queueLabel`.
- `CODEO_GATE_MAC_HOST` overrides `gate.macHost` for one run.

Check the setup with `codeo gate status`, which prints the effective settings, who holds the lock and what is queued, and with `/codeo:doctor`, whose `gate` row appears for `local` mode and prints as `fail` for any other invalid `gate.mode` value (any value but `github` or `local`).

## Running it

| Command | What it does |
|---|---|
| `codeo gate run <PR#>` | Validates one pull request and merges it. |
| `codeo gate run <PR#> --dry-run` | The same checks, and no GitHub write at all, whatever the outcome. The agy review still runs if it is configured. |
| `codeo gate run <PR#> --no-merge` | The same as a merging run, except that it never calls `gh pr merge`; the proof comment says "validated, not merged". |
| `codeo gate next` | Takes the oldest pull request carrying the queue label that the gate would accept and runs it. A queued pull request it would refuse (a draft, a fork, an author without write access) is skipped, with one `skipping PR #<n>: <reason>` line on stderr and no change to its label or comments. Prints that nothing is queued (or that nothing queued can be validated), and exits 0, when there is none. |
| `codeo gate watch [--interval <s>] [--once]` | Loops `next`; the interval is 60 seconds by default. `--once` runs one cycle. Exits 0 on `INT` or `TERM` between cycles. |
| `codeo gate status` | Prints the lock holder and the queue. |
| `codeo gate settings` | Prints the effective settings, one `key=value` per line. |

Every line it prints starts `codeo gate: `.

### Exit codes

| Code | Meaning | On the pull request |
|---|---|---|
| 0 | Merged; or a green `--dry-run` or `--no-merge`; or nothing queued | Merged, then one proof comment |
| 1 | A gate failed, or the trial merge conflicted | The queue label is removed and one failure comment is posted |
| 2 | Usage, an invalid setting, no usable `.codeo/config.json` (or not a git repository), a missing prerequisite, a refused pull request, or `gate.mode` is not `local` for a merging run | The label is kept, no comment |
| 3 | The pull request head or `origin/main` moved during the run; nothing merged | The label is kept, one comment says the pull request will be re-validated |
| 4 | Infrastructure: `gh` or the network failed, `shellcheck` is missing or is a version other than the pin, a required Mac is unreachable or lacks bash 4.3, a required review did not run, the merge call itself failed (a call that failed after the pull request was merged, deleting the branch say, counts as merged: exit 0 with the proof comment), or (`next` and `watch`) a gate failed and `gh` could not take the label off | The label is kept and no comment is posted, except in the last case, where the failure comment was posted |
| 75 | Another run holds the lock | The label is kept, no comment |

A hung test run holds the lock: the Linux gates have no local time limit, and only the Mac job has one (1800 seconds, when `timeout` or `gtimeout` exists). Stop a stuck run by hand, and the next one sweeps what it left.

A refused pull request is one that is closed, a draft, aimed at another base, from a fork, or by an author without write, maintain or admin permission on the repository. When the permission read itself fails, the pull request is refused too (fail closed, exit 2).

## What runs from where

A queued pull request's tests run on your hardware, so the gate limits who can queue one: only a same-repository pull request whose author has write, maintain or admin permission is accepted.

A run makes two temporary worktrees under `<git-common-dir>/codeo/gate/`: `main-<sha>`, a trusted copy of `origin/main`, and `trial-<PR>`, the trial merge. `scripts/qc-verdict.sh` runs from the `main` copy against the trial tree, with exact SHAs, so a pull request that rewrites it to `exit 0` still fails. `scripts/containers.sh --check`, `tools/shellcheck.sh` and `tests/run.sh` run in the trial worktree, because they judge its content. `gate-mac.sh` and `review.sh` are the gatekeeper's own installed copies, never the pull request's. The settings those scripts read are the gatekeeper's too: the `.codeo/config.json` of the checkout you started the gate in is the only configuration the gate trusts, and the pull request's own `.codeo/config.json` (which a pull request may change) is never used for the gate's, the review's or the Mac's settings. Before the review starts, the gate replaces the trial tree's copy with yours, in the working tree and in one extra commit on top of the trial merge (a pull request that deletes the file, or replaces it or `.codeo` with a link, gets yours all the same), and `review.agy.command` must then be a bare name found on `PATH` or an absolute path: a relative path with a slash would resolve inside the pull request's tree, so it is refused (exit 4, the label is kept). The four gates that run in the trial tree (`scripts/containers.sh --check`, `tools/shellcheck.sh`, `tests/run.sh`, and on the Mac `tests/mac-check.sh`) execute the pull request's own code by design, so they are as trusted as the pull request's author, which is why only writers may queue one. The trial merge commit is made as `codeo-gate <gate@codeo.invalid>`, not as you. On every exit path, `INT` and `TERM` included, both worktrees, the `refs/codeo-gate/*` refs and the Mac's job and temporary files are removed (see [The Mac](#the-mac)), and a run that takes the lock first sweeps what a crashed one left.

Every gate except the Mac pipeline (`mac_start`) is started with `SIGINT` and `SIGQUIT` at their default, because the job that launches it resets them, so a test that traps `INT` sees it. A gatekeeper that was itself started with `SIGINT` ignored (a background job of a non-interactive script, say) cannot undo that. The `tests/run.sh` gate runs without the gatekeeper's `CODEO_*` variables, except `CODEO_TEST_JOBS` and `CODEO_TEST_TIMES`, which are the runner's own settings; `tests/run.sh` also drops them for the test files it starts. Every timestamp the gate prints is UTC (`…Z`), whatever the host's time zone and whether `TZ` is set.

## The Mac

With a `gate.macHost`, the gatekeeper sends the Mac one tar stream over `ssh`: a complete `git bundle` of the trial commit and the gatekeeper's own `gate-mac.sh`. No credential is sent. On the Mac, in a directory made with `mktemp -d`, `gate-mac.sh` initialises an empty repository, fetches the bundle and checks the commit out detached, then runs `bash tests/mac-check.sh`, with `/opt/homebrew/bin:/usr/local/bin` in front of `PATH`. Because the bundle holds the whole history, it is slow on a very large repository. The `ssh` call sets `BatchMode=yes`, `ConnectTimeout=10` and a keepalive (`ServerAliveInterval=30`, `ServerAliveCountMax=3`), so a connection that goes silent ends after about 90 seconds instead of hanging.

Only three outcomes are infrastructure, which retries the pull request (exit 4 under `required`): `ssh` exit 255 (unreachable), a remote exit 3 (no bash 4.3, no git, a bad bundle) and a `timeout` exit 124. Any other `mac-check` exit, 127, 137 and 143 included, is a failure of the pull request; so is a `mac-check` that itself exits 3, 124 or 255, which `gate-mac.sh` reports as 1 so that a pull request's script cannot pose as an outage. Under `advisory` a Mac failure or an unreachable Mac is noted and the merge proceeds. The Mac job stops when the run ends for any reason. The tar stream is preceded by its byte count and the `ssh` input stays open until the run is over, so a Mac that sees that input close knows the gatekeeper is gone (the gate was interrupted or cancelled the run after a Linux failure, or the `timeout` killed `ssh`): it ends the job's whole process group and removes its temporary directory. A connection that drops without ever closing is noticed only when the Mac's `sshd` does, by its own keepalive.

### Setting up the Mac

- Install Homebrew bash 4.3 or later (`brew install bash`) in `/opt/homebrew/bin` or `/usr/local/bin`, which `gate-mac.sh` puts first on `PATH`; the stock `/bin/bash` 3.2 is not enough. Install `git` and `jq` too: `tests/mac-check.sh` runs `jq --version`, and the suites it runs use `jq`.
- Turn on Remote Login on the Mac (System Settings, General, Sharing); without it `ssh` is refused whatever `~/.ssh/authorized_keys` holds.
- Add the gatekeeper's public key to the Mac's `~/.ssh/authorized_keys`.
- Check that `ssh -o BatchMode=yes <host> true` answers from the gatekeeper without a prompt.
- Set the host with `gate.macHost` in `.codeo/config.json` (or `CODEO_GATE_MAC_HOST`); `/codeo:doctor`'s `gate` row probes it with the same `ssh` check.

What runs there is `tests/mac-check.sh`. With `gate.macMode` `advisory`, a Mac pass prints nothing; a Mac failure or an unreachable Mac prints one line on stderr, `codeo gate: mac (advisory): <kind> (exit <rc>); not blocking`, and the merge is not stopped, so read the output and not only the exit status.

## The agy review

`gate.prReview` set to `advisory` or `required` runs `review.sh run pr` on the trial tree, with your `review.agy.*` settings (see [What runs from where](#what-runs-from-where)). Setting either value is your standing consent to send that tree to Google. `--dry-run` still runs the review. Under `advisory` a finding is noted and never blocks. Under `required` only a validated blocking finding fails the pull request (exit 1); any other `review.sh` failure is infrastructure (exit 4, the label is kept).

## The queue

`next` reads up to 1000 pull requests carrying `gate.queueLabel` and serves them oldest first, skipping any that it would refuse (see the end of [Exit codes](#exit-codes)): a refused pull request keeps its label and does not delay the others, and when every queued pull request is refused `next` exits 0 like an idle cycle. A pull request stuck on exit 3 or 4 keeps its label and is retried every interval, so it delays the ones behind it (head-of-line blocking). `watch` naps for the interval after an idle cycle and after exit 2, 3, 4 or 75, but not after a merge or a gate failure that took the label off; a failure whose label `gh` could not take off counts as exit 4 for `next` (one failure comment per interval, not one every few seconds). To let the others pass, remove its label by hand.

## Running it under systemd

The gate ships no unit files. To poll every minute from a user timer, with the repository at `/home/you/project`:

```ini
# ~/.config/systemd/user/codeo-gate.service
[Unit]
Description=codeo gate: take the oldest queued pull request

[Service]
Type=oneshot
WorkingDirectory=/home/you/project
ExecStart=/usr/bin/env codeo gate next
SuccessExitStatus=75
```

```ini
# ~/.config/systemd/user/codeo-gate.timer
[Unit]
Description=codeo gate: poll the queue

[Timer]
OnBootSec=1min
OnUnitInactiveSec=1min

[Install]
WantedBy=timers.target
```

Enable it with `systemctl --user enable --now codeo-gate.timer`. Exit 75, a busy lock, is treated as success; other non-zero exits show in `journalctl --user -u codeo-gate`.

## Turning off the GitHub workflows

The gate does not edit or remove `.github/workflows/`. If the local queue replaces them, disable them yourself.

## First run

The first dry-run on a Linux gatekeeper and a real Mac, with the Mac host set in `CODEO_GATE_MAC_HOST`, exited 0. Four things have not been run: a pull request that merges through the gate, `codeo gate run <PR#> --no-merge` and its proof comment, `codeo gate watch`, and the Mac host read from `gate.macHost` in `.codeo/config.json` instead of the environment. Start with `codeo gate run <PR#> --dry-run`, then `--no-merge`, before letting `watch` merge. Run the dry-run with `TZ` unset, and check that the host's `shellcheck --version` equals what `tools/shellcheck.sh --pin` prints: any other version stops the run with exit 4.
