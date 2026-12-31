# Quick start: from a bare host to codeo home

> **Status:** current. It covers a macOS, Linux or WSL2 host with nothing installed and ends with your home container running.

This guide takes a machine with none of codeo's tools and brings it to a running `codeo home`, then through one issue. Each step names the page that explains the part it uses.

## Contents

| Section | What it covers |
|---|---|
| [Before you start](#before-you-start) | What you get, and the five steps |
| [1. Prerequisites](#1-prerequisites) | bash 4.3 or later, `flock`, `jq`, `git`, `gh`, Docker |
| [2. Log in](#2-log-in) | `gh auth login` |
| [3. Install the codeo command](#3-install-the-codeo-command) | The host command and its man page |
| [4. Start the home container](#4-start-the-home-container) | `codeo home`, then `codeo shell home` and `claude` (or `agy`) once |
| [5. Your first issue](#5-your-first-issue) | File it, start it, finish it |
| [Or use a sandbox](#or-use-a-sandbox) | The same flow in an sbx sandbox |
| [A home checkout on the host instead](#a-home-checkout-on-the-host-instead) | `claude` and the plugins on the host, a clone, `CODEO_HOME_CLONE` |
| [When something fails](#when-something-fails) | The usual failures and their one-line fixes |

## Before you start

You get one long-lived container, the home container `codeo-<owner>-home`, where you file and start issues, and then one container per issue, `codeo-<owner>-<N>`, where the workflow for that issue runs. `<owner>` is the lowercase slug of your GitHub login, so two people on one machine keep separate containers; the names `codeo-home` and `codeo-<N>`, with no owner, are still found by `codeo`. Both are dev containers on your machine; the `codeo` command starts, lists and removes them.

```mermaid
flowchart TD
    A["1. Prerequisites"] --> B["2. Log in"]
    B --> C["3. Install the codeo command"]
    C --> D["4. Start the home container"]
    D --> E["5. Your first issue"]
```

Windows runs everything inside WSL2, as Linux.

## 1. Prerequisites

| Tool | Needed for | macOS | Linux and WSL2 |
|---|---|---|---|
| bash 4.3 or later | `codeo` and the installer | `brew install bash` | the distribution's bash |
| `flock` | `codeo` | `brew install flock` | `util-linux` |
| `jq`, `git`, `curl` | the plugin and `codeo` | `brew install jq git` | the distribution's packages |
| `gh` | GitHub access | `brew install gh` | the distribution's package, or [cli.github.com](https://cli.github.com) |
| Docker with BuildKit (Docker 23 or later) | the dev containers | Docker Desktop | Docker Engine |

macOS ships bash 3.2, which `codeo` cannot use. `codeo` starts with `#!/usr/bin/env bash`, so Homebrew's bash must come first on `PATH`. Check it:

```bash
bash --version
```

The first line must say 4.3 or later. If it says 3.2, put Homebrew's `bin` first on `PATH` (`/opt/homebrew/bin` on Apple silicon, `/usr/local/bin` on Intel) in your shell profile. The requirements of each tool are in [Installing](installing.md#requirements), [the `codeo` command](../.devcontainer/README.md#installing-the-codeo-command) and the [home checkout](home-checkout.md#the-home-checkout) page.

## 2. Log in

```bash
gh auth login
```

`gh auth login` signs the GitHub CLI in. `claude`, or `agy`, runs in the home container, where you sign in once (step 4); the host needs no `claude`, no `agy` and no plugin. The containers are named for your GitHub login, so `codeo home`, `issue`, `shell`, `rm`, `list` (when `docker` is installed and answers), `open` and `serve install`, `check`, `uninstall`, `add` and `remove` stop with `cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)` while `gh` is signed out on the host (`serve uninstall` on a worker does not ask `gh`; elsewhere it has already removed its key line, `serve.conf` and `docker-config/config.json` first; `rm`, `shell` and `open` do not ask with `--sandbox`; `issue` does not ask with `--sandbox` or when `codeo default sandbox` saved the sandbox as the default and `--container` is not given). `home` and `shell home`, and `issue` unless it starts a sandbox, stop with `Docker is not available` before they ask, when Docker is missing or does not answer.

## 3. Install the codeo command

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --cli-only
```

`install.sh` installs the `codeo` command, its man page, its bash and zsh completions and its six helper scripts, and checks every file against the release's `SHA256SUMS` before it writes the first one. `--cli-only` needs no `claude`, no `agy` and no `jq`; a host that also runs `claude` or `agy` runs the same command without `--cli-only` to get the plugins in the same run.

Put `~/.local/bin` on `PATH`. In zsh, add this line to `~/.zshrc`; in bash, add it to `~/.bashrc`, or to `~/.bash_profile` on macOS:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

Open a new terminal, then check the command and its manual:

```bash
codeo --version
man codeo
```

When `man` does not find the page, add its directory. Put this line in the same shell profile as the `PATH` line:

```bash
export MANPATH="$HOME/.local/share/man:$(manpath 2>/dev/null)"
```

The install line also writes the completions. bash-completion 2.8 or later loads `~/.local/share/bash-completion/completions/codeo` by itself when `BASH_COMPLETION_USER_DIR` is unset and `XDG_DATA_HOME` is unset or `~/.local/share`; for any other setup (bash-completion before 2.8, Homebrew's 1.x, a custom `XDG_DATA_HOME` or `BASH_COMPLETION_USER_DIR`), add `source ~/.local/share/bash-completion/completions/codeo` to `~/.bashrc`. zsh needs the directory on `fpath`: add the first line to `~/.zshrc` before any `compinit` already in it, and when `~/.zshrc` has none, add the second line after the first:

```bash
fpath=(~/.local/share/zsh/site-functions $fpath)
autoload -U compinit && compinit
```

Open a new terminal, and `codeo <Tab>` completes the commands. `codeo` never edits a shell profile.

`codeo help` lists the commands and `codeo help <command>` explains one. `codeo update` brings the command, its scripts, the man page, the completions, any installed host codeo plugin in Claude Code or `agy` (unless `--cli-only` is given), and a clean running home checkout up to date, and prints concise drift hints when a home image rebuild is still needed. On a [pool](../.devcontainer/README.md#a-pool-of-hosts) controller, `codeo update` from codeo's own repository also updates every worker; see [Updating a pool](updating.md#updating-a-pool). An installed `codeo` that predates the man page does not fetch it during that update; the new `codeo` it leaves behind carries a copy of the page, and the first `codeo` command you run afterwards (any command except `update`) writes it to `~/.local/share/man/man1/codeo.1` when nothing is there, without a message and without touching a page that exists. One that predates the completions does not write them either, so run `codeo update` again to install them. See [*Installing the `codeo` command*](../.devcontainer/README.md#installing-the-codeo-command).

## 4. Start the home container

The installer in step 3 already put the six scripts in `$CODEO_HOME` (default `~/codeo`, which `codeo` then uses because it exists); `codeo` downloads one only when it is missing. `codeo home` and `codeo shell home` need no clone of the project on the host, because the home container clones `main` itself:

```bash
codeo home
codeo shell home
```

`codeo home` builds the image and starts `codeo-<owner>-home`; the first build takes a few minutes. `codeo shell home` opens a shell in it. There, run `claude` and sign in once: the container's `claude` and its plugins live on the home volume, so the sign-in stays until you remove the volume.

**To run codeo on `agy` instead of Claude Code**, save the engine on the host before `codeo home`:

```bash
codeo engine agy
codeo home
codeo shell home
```

The start script then installs codeo into `agy`, and in the shell you run `agy` once and sign in; `~/.gemini` is on a volume, so that sign-in stays too. `--engine claude|agy` on `home`, `issue` and `go` overrides the saved engine for one run. A pool or service host does not receive your engine: run `codeo engine agy` there too ([the engine](../.devcontainer/README.md#running-on-claude-or-agy)). On a Mac over SSH the build can stop on a locked keychain; see [the keychain over SSH on macOS](../.devcontainer/README.md#the-keychain-over-ssh-on-macos).

## 5. Your first issue

In the shell of the home container, start `claude` (or `agy`) and file the issue:

```text
/codeo:issue
```

Then run these on the host, with no clone and no `CODEO_HOME_CLONE`. `codeo go` and `codeo done` run in the home container `codeo-<owner>-home`, and start it when it is stopped. With no home container and no home checkout they stop with `codeo: go: home: no home container and no home checkout: run codeo home, sign in to claude in it with codeo shell home, then run this again` (`sign in to agy` under `agy`; `codeo: done: no home container and no home checkout: …` for `done`). The host needs no host clone and no host `claude`; its prerequisites are the ones in [1. Prerequisites](#1-prerequisites).

The one-command route starts issue N, which must be Ready on the board, runs its init step in the home container and starts the issue's container on a pool host when the home container has a configured pool and a host answers, otherwise on this machine (a host-clone home or a home container with no pool starts locally). It prints the container, the branch and the host: `host:` is the pool host's name, the address the service answers on for a single-host service (what `home-launch: started on <x>` prints), or `local` when it started here without a service. When a pool host did not answer, `codeo issue` refuses to start a second container here, and `go` names the host and `codeo serve remove <name>`, which drops it from the pool:

```bash
codeo go <N>
```

It prints one line per step and stays quiet about Docker's build output; a `TODO` line, when there is one, shows beneath the last step:

```text
  ✓ [1/7] home  ready (1s)
  ✓ [2/7] branch  no existing branch for #42 (2s)
  ✓ [3/7] board  #42 is Ready (1s)
  ✓ [4/7] leases  checked (1s)
  ✓ [5/7] init  done (95s)
  ✓ [6/7] verify  feat/42-example (2s)
  ✓ [7/7] container  started codeo-alice-42 on local (48s)
devcontainer-start: TODO — <what to do next>
container: codeo-alice-42
branch: feat/42-example
host: local
```

**`codeo go` under `agy`.** The init step runs `agy --print` unattended, only in the home container; with a home checkout `go` stops and tells you to run `agy` there yourself or to use the home container. That run allows every shell command and replaces your saved `ask` rules with `command(sudo)`. The saved `deny` rules stay: a `command()` deny still stops the shell command, but a file-read deny stops only `agy`'s file tool, so a shell command there can read the container's `gh` token, as under Claude Code. Init reads the issue body, which is untrusted text: run `go` on issues you have read.

When a step fails, the captured output is printed. Add `--verbose` (or set `CODEO_VERBOSE=1`) to stream the build and start output live, both on local fallback and through a host service or pool host.

Alternatively, when you have started the issue yourself with `/codeo:init` in the home container and the host service is not set up, start only its container:

```bash
codeo issue <N>
```

With the host service, `/codeo:init` in the home container starts the issue's container itself, as `codeo go` does through the same pool, and you run no `codeo issue <N>`; if it cannot, it prints the manual commands. The service is optional and is set up once; see [*Running on the host*](setting-up.md#running-on-the-host).

`codeo list` (or `codeo ls`) shows your own issue containers and sandboxes, plus any named without an owner, as a table with your `home` container first:

```bash
codeo list
```

```text
ISSUE  KIND       NAME              WORKSPACE         STATE    UP/AGE   TREE   BRANCH
home   container  codeo-alice-home  codeo-alice-home  running  4 hours  dirty  main
#131   container  codeo-alice-131   codeo-alice-131   running  3 hours  clean  fix/a
```

`codeo list --verbose` adds the image, its freshness, resources, the workspace lock, and each container's labels and mounts.

Open a shell in the issue's container and continue the workflow there:

```bash
codeo shell <N>
```

To work in VS Code instead, run `codeo open <N>` (or `codeo open home` for the home container). It attaches VS Code to the container at its clone folder, `/workspaces/codeo-<N>`, in one window load; `codeo open <N>` applies the ownership gate and the `--override` of `codeo shell`, and refuses a container that another pool host holds (open it on that host). A project whose own `devcontainer.json` was written before the seed listed `Google.google-antigravity` adds it to its extensions by hand, because codeo does not rewrite a seed. See [.devcontainer/README.md](../.devcontainer/README.md#opening-a-container-in-vs-code).

When the pull request is merged, `codeo done <N>`, run on the host, proves the issue finished and removes its container:

```bash
codeo done <N>
```

To let `/codeo:init` start the container from the home container, set up the host service once: run `codeo update` (in a project other than codeo itself, first run `bash <plugin>/scripts/containers.sh --force` and commit and push the result to the base branch, since `codeo update` downloads from there), add `openssh-client` to the `apt` line of the project's `.devcontainer/Dockerfile` when it is not there (codeo's own already has it) and commit and push it to the base branch, pull it in the clone you run `codeo` from, run `codeo home --rebuild` there (the image is built from that clone when it is on the base branch; on another branch it is built from the base branch on the remote), then `codeo serve install` and `codeo serve check`. A project that already has `.codeo/overlays/init.md` also refreshes that seed file, and commits, pushes and pulls it in the home container's clone, or `/codeo:init` keeps printing the manual commands; steps 4 and 5 of [*Running on the host*](setting-up.md#running-on-the-host) say how, and the pull in step 5 is for every project. The host's `sshd` must run: on macOS turn on Remote Login, and on WSL2 run `sshd` inside the distribution and install the container engine there too. `tests/serve-live.sh` has run on a Linux host, on a Mac and in a WSL2 distribution; starting an issue's container from the home container is verified on Linux and, through the pool, on the Mac, and not on WSL2. More hosts join with `codeo serve add <name> <user>@<address>[:<port>]`, once the host has `codeo` installed and `codeo update` run on it (`add` sends your GitHub login for the host to record); the steps and the variables are in [*Running on the host*](setting-up.md#running-on-the-host), and in [*Starting an issue's container from the home container*](../.devcontainer/README.md#starting-an-issues-container-from-the-home-container) and [*A pool of hosts*](../.devcontainer/README.md#a-pool-of-hosts).

See [*Starting and finishing an issue with one command*](../.devcontainer/README.md#starting-and-finishing-an-issue-with-one-command) and [Your first workflow](first-workflow.md).

The dev container image installs agy, the Antigravity CLI. Add the word `agy` to `/codeo:qc` (or `agy & claude` for both) and agy reviews the code instead of Claude or beside it; sign in once by running `agy` in a terminal. Beside Claude Code this is off until the project or session opts in (`review.crossEngine` or `CODEO_CROSS_ENGINE=1`). See [the second reviewer](review-engine.md).

## Or use a sandbox

An sbx sandbox runs the per-issue flow without Docker (`codeo home` is still a Docker container); the host needs `sbx`. Choose it per command, or save it as the default (see [`.sbx/README.md`](../.sbx/README.md)):

```bash
codeo issue <N> --sandbox
codeo shell <N> --sandbox
codeo default sandbox
```

## A home checkout on the host instead

The home container is the home environment. A clone of the project on the host is the fallback: use it when you want `claude` on the host. Install `claude` on the host, run the install command without `--cli-only`, then clone the repository you installed codeo from (codeo itself, here) into a folder named `<codename>-home`:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash
git clone https://github.com/kbajpai/codeo.git ~/codeo-home
export CODEO_HOME_CLONE=~/codeo-home
```

Without `--cli-only`, `install.sh` also installs the codeo and superpowers plugins when `claude` or `agy` is on `PATH`; Claude Code and `agy` sessions that are already open need a restart (see [*Installing*](installing.md)). `CODEO_HOME_CLONE` always wins over the home container: with it set, `codeo go` and `codeo done` run in that clone, which must be a home checkout, and stop with `is not a codeo home checkout` when it is not. Without it they use the container, and use the current directory only when there is no container and it is a home checkout. See [the home checkout](home-checkout.md#the-home-checkout).

## When something fails

| Symptom | Cause | Fix | More |
|---|---|---|---|
| The image build fails or builds the wrong files | `CODEO_CONTEXT` is a leftover alias or export that points at a deleted or old clone | Run `alias` and look for `CODEO_CONTEXT`, then run `unset CODEO_CONTEXT` | [`CODEO_CONTEXT`](../.devcontainer/README.md#opening-a-container-from-the-command-line) |
| `install.sh` ends `install: bash 4.3 or later is required (found 3.2)`, or `codeo` fails with a command error from a bash feature | The system bash is 3.2 | Run `bash --version`, then `brew install bash` and put `/opt/homebrew/bin` first on `PATH` | [Prerequisites](#1-prerequisites) |
| `flock: command not found` | `flock` is not installed | `brew install flock` on macOS; `util-linux` on Linux | [Installing the `codeo` command](../.devcontainer/README.md#installing-the-codeo-command) |
| `error getting credentials` and `keychain cannot be accessed` during `codeo home` | The macOS login keychain is locked in an SSH session | `security -v unlock-keychain ~/Library/Keychains/login.keychain-db`, then run the command again | [The keychain over SSH on macOS](../.devcontainer/README.md#the-keychain-over-ssh-on-macos) |
| `codeo: command not found` | `~/.local/bin` is not on `PATH` | Add `export PATH="$HOME/.local/bin:$PATH"` to your profile and open a new terminal | [Install the codeo command](#3-install-the-codeo-command) |
| `codeo: go: home: no home container and no home checkout: run codeo home, sign in to claude in it with codeo shell home, then run this again` (or `codeo: done: no home container …`) | There is no home container, no `CODEO_HOME_CLONE` and the current directory is not a home checkout | Run `codeo home`, then `codeo shell home` and sign in with `claude`, then run the command again | [4. Start the home container](#4-start-the-home-container) |
| `codeo: go: board: the card of #<N> is <state>, not <Ready>; nothing started: run /codeo:triage and mark it Ready` | The issue's card is not in the Ready column | Run `/codeo:triage` in the home container and mark the issue Ready, then run `codeo go <N>` again | [Your first workflow](first-workflow.md) |
