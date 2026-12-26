# Docker Sandboxes (sbx) issue sandbox

An issue's work can run in a Docker Sandboxes (sbx) sandbox instead of a dev container. One script does it: `.sbx/codeo-sandbox.sh`. The home container stays a dev container; only the issue's work moves. A sandbox is named `codeo-<N>`, after its issue, and works in a clone folder `codeo-<N>` on the host.

## Prerequisites

The host is Linux, macOS or WSL2 with bash 4.3 or later, `git` and `curl`.

- `sbx` v0.53.0 or later, or `sbx.exe` reachable on `PATH` from WSL2. The script uses `sbx`, else `sbx.exe`; `CODEO_SBX` names the program instead. On macOS, `sbx` needs macOS 14 (Sonoma) or later on Apple silicon (Intel Macs are not on Docker's list), and no Docker Desktop: `brew trust docker/tap`, then `brew install docker/tap/sbx`.
- `sbx login`.
- `sbx secret set github --command 'gh auth token'`. The sandbox's `gh` holds a placeholder token; inside the sandbox `gh auth token` and `GH_TOKEN` print it and a push works with no login; where the real token is held was not shown.
- `sbx setup ssh` (experimental). It makes the `*.sbx` hosts resolve, which `open` needs.
- For a private repository, git credentials on the host. The sandbox's clone is made by the host's own `git` (`codeo issue --sandbox`), not through the `sbx` secret above, so the host needs its own credentials for `github.com`: run `gh auth setup-git`, or set a credential helper. `codeo` does not set one up for this route.
- A one-time network rule for the VS Code extension gallery, set before the setting below. On a host with no global network policy, run `sbx policy init balanced` first; without one the rule below is refused with `412 Precondition Failed` (`sbx` also asks for a policy when it creates its first sandbox). Under the default `balanced` policy the VS Code server in the sandbox gets `Server returned 403` from `*.gallery.vsassets.io` and `*.gallerycdn.vsassets.io`, and the failed install stops the remote extension host. `remote.downloadExtensionsLocally` does not cover `remote.SSH.defaultExtensions`, so the rule is the way:

```bash
sbx policy allow network "*.gallery.vsassets.io,*.gallerycdn.vsassets.io"
```

  The rule adds two global rules, one per host, which apply to every sandbox. `sbx policy rm network --resource <host>` removes one of them, run once per host. From WSL2 the same line runs through `sbx.exe`.
- VS Code with Remote - SSH, and this user setting, which installs the extensions in every sandbox:

```json
"remote.SSH.defaultExtensions": ["anthropic.claude-code", "timonwong.shellcheck", "bierner.markdown-mermaid"]
```

No file under `.vscode/` is committed. The first time VS Code connects to each `codeo-<N>.sbx` host it asks for the remote platform; `remote.SSH.remotePlatform` maps the host to `linux` and stops the question.

## Getting the script

Download the script once:

```bash
curl -fsSL -o codeo-sandbox.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.sbx/codeo-sandbox.sh
```

In another project, download the script from its own repository, on its base branch, where the files were committed:

```bash
curl -fsSL -o codeo-sandbox.sh https://raw.githubusercontent.com/<owner>/<repo>/<base>/.sbx/codeo-sandbox.sh
```

In a script rendered for a project, `CODEO_REPO_URL` defaults to the project's own repository, `https://github.com/<owner>/<repo>.git`, and the sandbox is `<codename>-<N>`. `.devcontainer/README.md` describes how a project gets these files (*Using this in another project*).

The `codeo` command runs this script for you: `codeo issue <N> [<branch>] --sandbox`, `codeo open <N>`, `codeo shell <N>`, `codeo rm <N>` and `codeo list` (`codeo ls`) stand for the commands below. A sandbox's row in `codeo list` shows the branch read from its clone and `-` for TREE: the clone belongs to the sandbox, so its tree state is not read. Install it as `.devcontainer/README.md` describes in *Installing the `codeo` command*. `codeo` runs the script from `~/codeo` (`CODEO_HOME`), so the clone `codeo-<N>` is made there, whatever directory the command is run from. It downloads the script into `~/codeo` the first time, and `codeo update` replaces it.

Run the commands from the directory that holds the downloaded file. The clone `codeo-<N>` is made in that directory. When `CODEO_SBX_IMAGE` is set, the script reads the image pin from the file it names, and refuses when that file is missing. Otherwise it reads `.sbx/claude-image` from the committed base branch (`origin/<base>:.sbx/claude-image`, falling back to `origin/HEAD:.sbx/claude-image`) so an unmerged issue branch cannot swap the sandbox image pin; pass `--allow-branch-container` (or set `CODEO_ALLOW_BRANCH_CONTAINER=1`) to read `codeo-<N>/.sbx/claude-image` from the branch first. No file beside the script is read. `CODEO_REPO_URL` names another repository to clone (default `https://github.com/kbajpai/codeo.git`), and `CODEO_CODE` names the VS Code program `open` runs, in place of `code`.

## On every host

These apply to every host, but they were observed on macOS only: on WSL2 the program is `sbx.exe` (the `sbx` commands below run as `sbx.exe`), and Linux was not tried:

- `sbx secret set github --command 'gh auth token'` resolves `gh`'s token and saves it as a global secret.
- A host with no global `user.name` and `user.email`, and no `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL` in the environment, gets the start script's git identity `TODO` in the sandbox: set them with `git config --global user.name 'Your Name'` and `git config --global user.email you@example.com`.

## On macOS

The script needs bash 4.3 or later and runs on a Mac with these additions to the prerequisites above:

- The stock bash is 3.2. Run `brew install bash` and make it the first `bash` on `PATH`.
- `codeo` also needs `flock`: `brew install flock` (see *Installing the `codeo` command* in `.devcontainer/README.md`).
- `code` must be on `PATH` for `open`: in VS Code, run *Shell Command: Install 'code' command in PATH*, or set `CODEO_CODE` to the program.
- Over SSH, `sbx login` does not open a browser from the SSH shell. It prints a one-time code and the URL `https://login.docker.com/activate`; open the URL on any machine and enter the code. On a locked login keychain it then fails with `macOS Keychain denied access` (the sign-in succeeded but the credentials could not be saved) until the keychain is unlocked with `security -v unlock-keychain ~/Library/Keychains/login.keychain-db` (see *The keychain over SSH on macOS* in `.devcontainer/README.md`, `#the-keychain-over-ssh-on-macos`); run `sbx login` again and it signs in and prints the warning `schedule credential exchange failed`, which does not stop the sign-in.
- `sbx setup ssh` enables the `*.sbx` hosts. On the macOS trial it warned that it could not pre-trust the host key yet, and the first connect trusted it on use; on WSL2 the program is `sbx.exe`, and Linux was not tried.
- git needs the Command Line Tools: `xcode-select --install` (Homebrew installs them). Without them `git` is a stub that opens an installer: `codeo-sandbox.sh issue` stops with one line telling you to run `xcode-select --install` before it clones, but `codeo issue <N> --sandbox` without a branch looks the branches up with the host's `git` first and can open the installer.

## Commands

| Command | `codeo` form | What it does |
|---|---|---|
| `bash codeo-sandbox.sh issue <N> <branch> [--yes]` | `codeo issue <N> [<branch>] --sandbox [--yes]` | After the confirmation described below, clones `<branch>` into `./codeo-<N>` (or checks the clone is on `<branch>`; when the clone exists and the sandbox does not, it fetches `origin` and fast-forwards the clone to `origin/<branch>`, and stops with one line when it cannot), creates the sandbox `codeo-<N>` with 2 CPUs and 4 GB of memory at the pinned image, and runs the dev container's start script in it. That prints `lock: took the lock for #<N> on <branch>` and then `ready` or `TODO` lines. Run again, it creates nothing and starts a stopped sandbox. It refuses, exiting 1, a sandbox whose lock is for another issue, holds none or cannot be read, or whose clone's origin is not the project's repository (see below). It ends by leaving the sandbox running detached (`sbx run -d`), so it does not stop when idle. The ask comes before the host clone is made: `codeo-track.sh confirm` runs first and, when the issue already has an `active` container or sandbox on record or a container `codeo-<owner>-<N>` (named for you) or `codeo-<N>` exists here, lists them and asks before anything is cloned or created (`--yes` answers yes; without a terminal and without it, `issue` stops and no clone is made); once created it records the `sandbox` row (see *The tracking comment* in `.devcontainer/README.md`). |
| `bash codeo-sandbox.sh open <N>` | `codeo open <N> [--sandbox]` | Starts the sandbox detached first (`sbx run -d`) when it is not, writes the window title in the sandbox and opens the sandbox's working folder in VS Code over SSH (`codeo-<N>.sbx`). It checks `ssh codeo-<N>.sbx -- true` first, without a prompt and with a 10-second timeout (`ssh.exe` with `sbx.exe`) and, when that fails, says to run `sbx setup ssh`. |
| `bash codeo-sandbox.sh shell <N>` | `codeo shell <N> [--container\|--sandbox]` | Opens a login bash in the sandbox's working folder. Start `claude` there. |
| `bash codeo-sandbox.sh end <N> [--force]` | `codeo rm <N> [--force] [--container\|--sandbox]` | Removes the sandbox when nothing in it is unpushed or uncommitted (see Ending a sandbox), and marks its row `removed` in the issue's tracking comment. |

`bash codeo-sandbox.sh --help` (or `-h`) prints the script's help on stdout and exits 0: seven sections, `NAME`, `SYNOPSIS`, `DESCRIPTION`, `OPTIONS`, `EXIT STATUS`, `ENVIRONMENT` and `EXAMPLES`. It runs before any argument is checked and calls no `sbx`, `docker`, `git` or `gh`. `--help` among a command's arguments, before a `--`, prints the same help. A usage error prints one usage line and then `Try 'codeo-sandbox.sh --help' for more information.` on stderr and exits 2, with nothing on stdout. A `--` ends the options, and an argument after it that begins with `-` is a usage error. `codeo --help` and `codeo help <command>` reach the same help through the `codeo` command; see *Help, exit codes and the manual* in `.devcontainer/README.md`. The `CODEO_*` variables the script reads are named where they apply above and in the `ENVIRONMENT` section of its help.

`codeo issue <N> --sandbox` finds the branch when none is given: the branch that holds `.codeo/<N>/init.md` on origin (see *Installing the `codeo` command* in `.devcontainer/README.md`). `codeo default sandbox` saves sandbox, in `~/codeo/default`, as the kind `codeo issue <N>` uses without a flag; `codeo default container` saves the other, and `codeo default` shows it. `codeo open`, `codeo shell` and `codeo rm` find the kind from the host, a sandbox `codeo-<N>` in `sbx ls`, or a Docker container named for the caller (`codeo-<owner>-<N>`) or by the legacy name `codeo-<N>`; `--sandbox` picks when both exist. `codeo open <N>` opens that sandbox, or the issue's dev container when that is what exists (see *Opening a container in VS Code* in `.devcontainer/README.md`). `codeo list` prints a sandbox as a row of the table with KIND `sandbox` and NAME `codeo-<N>`: WORKSPACE is the clone path `~/codeo/codeo-<N>`, STATE is `running`, `detached` or `stopped`, UP/AGE is `-`, TREE is `-`, and BRANCH is read from that clone (`-` with no clone). When `sbx` fails to list, `codeo list` (`codeo ls`) warns on stderr, still prints what the other program shows, and exits 1 (the full rule is in `.devcontainer/README.md`).

```mermaid
sequenceDiagram
    participant E as Engineer (Linux, macOS or WSL2 bash)
    participant S as codeo-sandbox.sh
    participant G as host git / git.exe
    participant X as sbx or sbx.exe
    participant B as sandbox codeo-N
    E->>S: issue N branch
    S->>G: git clone --branch branch into ./codeo-N (or check the clone is on branch)
    S->>G: git.exe safe.directory line, only with sbx.exe and only when missing
    S->>X: create --clone --name codeo-N at the pinned image (only when it does not exist; else start it)
    S->>B: write the sandbox marker, holding the sandbox's name codeo-N
    S->>B: env CODEO_CMD_MODE=1 GIT_AUTHOR_* bash .devcontainer/scripts/devcontainer-start.sh
    B-->>E: lock: took the lock for #N on branch, then ready or TODO lines
    S-->>E: one codeo-sandbox: line naming the next step, when the start script fails
    S->>B: container-name.sh --docker, compared with codeo-N
    S-->>E: exit 1 with one line when the lock is for another issue, missing or unreadable, or the origin is not the project's repository
```

The marker holds the sandbox's name, `codeo-<N>`. The start script reads it and takes the lock with `sandbox: codeo-<N>` and no volume line. A sandbox made before the marker held the name keeps `volume: unknown` in its lock, and `end <N>` ends it all the same. When the start script fails, `issue` ends with one `codeo-sandbox:` line that names the next step: fix the cause and run `issue <N> <branch>` again, or run `shell <N>` to look inside.

A sandbox is named `codeo-<N>` whoever owns it; its name carries no owner, so there is no ownership gate and `--override` is a usage error with `--sandbox`. After the start script has run, `issue` checks that the sandbox is the issue's and the project's, and refuses, exiting 1, in these cases (each message names the sandbox and the next step):

- the clone's lock is for another issue (`the sandbox is codeo-<N> but its lock is for codeo-<M>: end it and run issue <M> <branch>`);
- the clone holds no workflow lock (run `/codeo:init #<N>` on its branch, then `issue <N> <branch>` again), or the lock cannot be read;
- the clone's `origin` is not the project's repository (`the sandbox codeo-<N> does not hold github.com/<owner>/<name> (its origin is <origin>): end it with codeo-sandbox.sh end <N>, then run issue <N> <branch> again`, both repositories normalised to `github.com/<owner>/<name>`; `<origin>` reads `unreadable` when the origin cannot be read). `CODEO_REPO_URL`, when set, replaces the project's repository in this comparison.

An existing clone `codeo-<N>` is checked before the sandbox is created: when its `origin` is not the project's repository, or cannot be read, `issue` stops with `codeo-<N> does not hold github.com/<owner>/<name> (its origin is <origin>): move it away, then run this again` and creates nothing from it. The same comparison then runs again on the sandbox's clone, as above.

The origin is compared as host and path: case, the scheme, `user:password@`, a leading `www.`, a trailing `/` or `.git` and an scp-style `host:path` colon do not count, so credentials in the URL are ignored and never printed. An origin that cannot be read is a refusal, and the message says `unreadable`.

With `sbx.exe` from WSL2, the sandbox's working folder is `/wsl.localhost/$WSL_DISTRO_NAME<the clone's path on the host>`, and only Windows Git can fetch from the sandbox. `issue` adds a `safe.directory` entry to Windows Git's global config once, or prints the `git.exe config` line as a `todo:` when `git.exe` is missing; `end` fetches with `git.exe`. The entry is written `%(prefix)///wsl.localhost/<distro><the clone's path on the host>`, which is the clone's path as Windows Git sees it.

The start script turns on `remoteControlAtStartup` in the sandbox, as it does in a dev container. That is untried in a sandbox, and so is Remote Control from one.

## Ending a sandbox

`end <N>`, or `codeo rm <N>` (which runs `bash codeo-sandbox.sh end <N>` from `~/codeo`, passes `--force` on, and adds one line on stderr when it exits non-zero: without `--force`, `codeo rm <N> --force removes it anyway; commits on its branches are kept in ~/codeo/codeo-<N>; uncommitted work, stashes and commits only on a detached HEAD are not`, only when the script refused over unpushed or uncommitted work, not when it could not read or reach the sandbox (the one refusal `--force` passes, no branches after the fetch, gets `codeo rm <N> --force removes it anyway` instead); with `--force`, `to remove it anyway, discarding whatever it holds: sbx rm --force codeo-<N>`, left out when the script already named that command, or when `sbx ls` lists no `codeo-<N>`; it is printed when `sbx ls` cannot list or no `sbx` program is installed), replaces the `docker rm -f codeo-<N>; docker volume rm codeo-<N>` line that a dev container would take by hand, and is what `/codeo:close` and `/codeo:cleanup` print for a sandbox as they do for a dev container. `codeo rm` is the only way `codeo` ends a sandbox, and the rules below are the script's. Close any VS Code window connected to `codeo-<N>.sbx` first: the removal uses `sbx rm --force`, which cuts the window off.

```mermaid
flowchart TD
    A[end N] --> B{sandbox exists?}
    B -- no --> Z1[exit 1: no sandbox codeo-N]
    B -- yes --> C[start it if stopped]
    C --> D[git fetch sandbox-codeo-N in ./codeo-N]
    D -- fails --> Z2[exit 1, nothing removed: names sbx rm --force codeo-N]
    D --> F[git fetch origin]
    F -- fails --> Z3[exit 1: cannot prove anything is pushed, nothing removed]
    F --> P[git fetch origin pull-request heads into refs/remotes/origin/pr/]
    P -- fails --> Z6[exit 1: cannot prove anything is delivered, nothing removed]
    P --> E{any branch under refs/sandboxes/codeo-N/?}
    E -- none, no --force --> Z5[exit 1: nothing can be proved, nothing removed]
    E -- some, or --force --> G{commits under refs/sandboxes/codeo-N/ not on any origin branch or pull-request head?}
    G --> U{uncommitted changes, stashes or a detached HEAD in the sandbox?}
    U -- exec fails --> Z7[exit 1: could not check, nothing removed]
    U -- none, no unpushed commits, no --force --> R[sbx rm --force codeo-N] --> R1[delete the refs under refs/sandboxes/codeo-N/, print removed]
    U -- some, or unpushed commits, no --force --> Z4[list up to 10 commits, list the uncommitted work, exit 1, nothing removed]
    U -- with --force --> R2[sbx rm --force codeo-N]
    R2 --> R3[move the refs to refs/codeo/ended/codeo-N/UTC/, say where they are kept]
    R3 -- uncommitted work --> R4[say its uncommitted work was not kept]
```

`end` fetches the sandbox's branches into `refs/sandboxes/codeo-<N>/` in `./codeo-<N>`, fetches `origin` and its pull-request heads (`refs/remotes/origin/pr/*`), and lists the commits that are on no `origin` branch and no pull-request head: a commit reachable from a pull request's head counts as delivered. With none, a plain `end` removes the sandbox and deletes the refs under `refs/sandboxes/codeo-<N>/`. With some, it removes nothing and lists up to 10 of them: push them from the sandbox, or run `end <N> --force`, which removes the sandbox, with or without unpushed commits, and sets the refs aside under `refs/codeo/ended/codeo-<N>/<UTC>/` in the clone (`<UTC>` is the time as `20261118T021500Z`). Recover them with `git -C codeo-<N> log refs/codeo/ended/codeo-<N>/<UTC>/<branch>`; delete them with `git -C codeo-<N> for-each-ref --format='delete %(refname)' refs/codeo/ended/codeo-<N>/ | git -C codeo-<N> update-ref --stdin`. A ref step that fails after the removal is one line naming the clone, and exits 1, because the sandbox is already gone. `end` also refuses when the fetch leaves no branches under that prefix, because then nothing can be proved; `--force` removes it anyway. It needs the clone `./codeo-<N>` and refuses without it.

`end` also looks inside the sandbox before it removes anything, with `git status --porcelain --branch` and `git stash list` run through `sbx exec`. It lists uncommitted changes (up to 10 lines), stashes (up to 10) and a detached HEAD, and removes nothing while any of them is there: commit and push from the sandbox, or run `end <N> --force`, which removes the sandbox and says `its uncommitted work was not kept`. Uncommitted work is not saved under `refs/codeo/ended/`. When the check itself fails, `end` removes nothing, with or without `--force`.

When `end` cannot start the sandbox or fetch from it, it also removes nothing, with or without `--force`, and exits 1 with one line that names `sbx rm --force codeo-<N>`. That command removes the sandbox and discards whatever it holds, so run it only when nothing in the sandbox is wanted.

## The image pin

`.sbx/claude-image` is one line, the Claude image as `docker.io/sbx/claude@sha256:<64 hex digits>`. `issue` creates the sandbox from it, reading it from the file `CODEO_SBX_IMAGE` names when that is set, else from committed `origin/<base>:.sbx/claude-image` (`origin/HEAD:.sbx/claude-image` fallback) by default, and only reading `codeo-<N>/.sbx/claude-image` from an unmerged branch when `--allow-branch-container` or `CODEO_ALLOW_BRANCH_CONTAINER=1` is given; it refuses when none is found or the line holds anything else. Moving the pin is an edit to `.sbx/claude-image`, with a line in `CHANGELOG.md`. A sandbox that exists keeps the image it was created from. In another project `.sbx/claude-image` is a seed file: codeo writes it once, never overwrites it, and it is yours to change.

## What the sandbox contains

The sandbox runs Docker's pinned image, which holds the agent's tools but not a project's language toolchain. The pin has to stay a `docker.io/sbx/claude@sha256:` digest, so the project's `.devcontainer/Dockerfile` does not apply to the sandbox. A project whose build needs a toolchain runs its suites in the dev container (`codeo issue <N> --container`), or installs the toolchain inside the sandbox itself. sbx can save a template (`sbx template save`, cited in `docs/dev-environment-sbx-evaluation.md` as U16's workaround); that was not tried here and is not verified.

## Stopped sandboxes

A sandbox that only `sbx create` and `sbx exec` have started stops by itself about a minute after the last `exec` ends, with nothing attached to it. A sandbox left idle that way is soon `stopped`, and an open VS Code window loses its host. One started with `sbx run -d --name codeo-<N>` stays `running (detached)` while idle: two sandboxes started that way stayed up through four idle minutes, and ten stop-and-start cycles of one left the other running. `issue` and `open` both start the sandbox with `sbx run -d --name codeo-<N>`, so it stays up while idle. `shell` and `end` start a stopped sandbox through `exec`, so after them the sandbox stops again when idle; `open <N>` brings it back.

## Recording the sandbox on the issue

`issue` adds a `sandbox` row (`codeo-<N>`, the host's name, `active`) to the issue's tracking comment, and `end` marks it `removed` once the sandbox is gone. `.devcontainer/codeo-track.sh` writes the comment; `codeo-sandbox.sh` runs it from beside itself (`CODEO_TRACK` names another), so download it next to the script or run `codeo update`, which fetches all four scripts (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh` and `codeo-track.sh`):

```bash
curl -fsSL -o codeo-track.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-track.sh
```

In another project the line is `curl -fsSL -o codeo-track.sh https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo-track.sh`.

The tracker takes the repository from `CODEO_REPO_URL`, else from the `origin` of the checkout it runs in, else the upstream default; `codeo-sandbox.sh` runs it with `CODEO_REPO_URL` set to the repository it clones from (the variable, else the upstream default), so it records against that repository whatever directory it runs in. Without `codeo-track.sh` the script prints one `codeo-sandbox: note:` line and records nothing. A record that fails (`gh` missing or not logged in) prints one `track:` line naming the row to add by hand and never fails `issue` or `end`. `.devcontainer/README.md` describes the comment.

## The host record

`issue` writes a record of the host into the sandbox as `~/.codeo-host`, outside the clone, so it is never committed or pushed. `codeo-host.sh` reads it (`capture --source sandbox`) from beside `codeo-sandbox.sh` (`CODEO_HOST` names another); `codeo update` fetches it. To download it by hand next to the script:

```bash
curl -fsSL -o codeo-host.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-host.sh
```

In another project the line is `curl -fsSL -o codeo-host.sh https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo-host.sh`.

The record holds the host's machine name, its pool role and pool host (`pool_role`, `pool_name`), user, OS and version, architecture, CPUs, memory (rounded to the nearest GiB), LAN IP and Wi-Fi name, and the engine as `sbx <version>` (for example `sbx v0.54.1`). A fact the host cannot supply reads `unknown: <reason>`, a command that exits non-zero with output reads `unknown: <cmd> failed`, and a LAN IP or memory read under WSL2 is read inside the WSL VM and ends `(WSL2 VM, <distro>)` (the address reads `(WSL2 VM, <distro>)` unless `wslinfo --networking-mode` prints `mirrored`, where the address is the Windows machine's and reads plain; the memory caveat holds in both modes). The public IP is never read. The record is written once, when the sandbox is created, and never refreshed. A sandbox that has none (one created without a record) gets one only from `codeo issue <N> --sandbox`, marked `after_creation=yes`, and its `image` reads `unknown: the image pin is not read for an existing sandbox`; `/codeo:meta` shows such a record as a `Recorded by` row; `shell` and `open` write none, and `/codeo:meta` in such a sandbox says so and names that command. Without `codeo-host.sh` beside the script, the script prints one `codeo-sandbox: note:` line and writes no record; a capture or write that fails prints one note and never fails the command. `/codeo:meta` shows the live table (`### This sandbox, now`, with extended details under `--verbose` / `--full`) followed by the host record inside the sandbox as a snapshot taken at creation, worded "this sandbox". `.devcontainer/README.md` lists the keys.
