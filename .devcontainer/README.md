# Dev container

The dev container comes in two kinds. Each is its own clone in its own Docker volume.

An issue can also run in a Docker Sandboxes (sbx) sandbox instead of an issue container; `.sbx/README.md` describes that route.

| | Home container | Issue container |
|---|---|---|
| Clone of | `main` | the branch `/codeo:init` pushed |
| Clone folder | `codeo-home` | `codeo-<N>` |
| Volume, Docker name (`docker ps`) and hostname | `codeo-<owner>-home` | `codeo-<owner>-<N>` |
| VS Code window title, and the terminal title in cmd mode (`shell` sets it once; the prompt `dev@codeo-<owner>-<N>` names the terminal after that) | `codeo [home]` | `codeo [#<N>]` |
| Workflow lock | none | taken at start |
| Where these run | `/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`, `/codeo:wiki` (once the project has added its role-guard overlay for it) | `/codeo:plan` through `/codeo:close` |

`<owner>` is the caller's GitHub login, read with `gh api user` on the host, so `gh` must be signed in there; `CODEO_OWNER` does not choose it. The container carries the raw value in its `codeo.owner` label; the names carry a slug of it: lowercase, each run of anything but `a-z` and `0-9` one `-`, at most 24 characters. The clone folder carries no owner. The table is the command-line route's; a container opened through VS Code is named by its folder alone (see *Opening a container*).

`/codeo:doctor`, `/codeo:meta` and `/codeo:setup` run in either.

`/codeo:init` runs in the home container, or in a host clone named `<codename>-home` (see [The home checkout](../docs/home-checkout.md)), and hands off to the issue's container. The home container and one or more issue containers can run at the same time, as can two issue containers: each has its own name, clone and volume.

## Opening a container

In VS Code, run **Dev Containers: Clone Repository in Named Container Volume…** (the unnamed variant never asks for a name).

- Home container: repository URL `https://github.com/kbajpai/codeo`, volume `codeo-home`, folder `codeo-home`.
- Issue container: repository URL `https://github.com/kbajpai/codeo/tree/<branch>`, volume `codeo-<N>`, folder `codeo-<N>`. `/codeo:init` prints these with the branch and number filled in.

A container opened this way keeps the bare name of its folder (`codeo-home`, `codeo-<N>`) and mounts the shared `codeo-gh` and `codeo-git` volumes: its `devcontainer.json` is a seed file with no owner in it, and the container has no `codeo.owner` label, so `codeo rm` and `codeo shell` refuse it (see *Containers with no owner*): remove it with `docker rm <name>` or from VS Code. Every user of one Docker daemon shares those two credential volumes. On a shared daemon use the command-line route (`codeo home`, `codeo issue <N>`), which gives each owner their own.

## Opening a container from the command line

A container also opens from a terminal on the host, with no VS Code. One script does it: `.devcontainer/codeo-container.sh`.

The host needs Docker with BuildKit (Docker 23 or later builds from a Git URL in the daemon) and `curl` once, to download the script. It needs nothing else. `git` on the host is used only to seed the container's git identity.

Download the script once:

```bash
curl -fsSL -o codeo-container.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-container.sh
```

To write the host record into the container, fetch the host reader beside it:

```bash
curl -fsSL -o codeo-host.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-host.sh
```

To record the container on the issue, fetch the tracker beside it:

```bash
curl -fsSL -o codeo-track.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-track.sh
```

To let the home container start issue containers on a Linux, macOS or WSL2 host, fetch the host service and the pool script beside it (see [Starting an issue's container from the home container](#starting-an-issues-container-from-the-home-container)):

```bash
curl -fsSL -o codeo-serve.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-serve.sh
curl -fsSL -o codeo-pool.sh https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-pool.sh
```

Without `codeo-host.sh` beside `codeo-container.sh`, no host record is written. Without `codeo-track.sh` beside `codeo-container.sh`, nothing is recorded on the issue. A container opened through VS Code's **Clone Repository in Named Container Volume…** records the branch row alone (`/codeo:init` adds it); the container, image and volume are not recorded.

Run the commands from the directory that holds the downloaded files.

The `codeo` command runs the same script for you; see *Installing the `codeo` command* below. Its form is shown beside each long form.

| Command | `codeo` form | What it does |
|---|---|---|
| `bash codeo-container.sh home` | `codeo home` | Opens the home container `codeo-<owner>-home`, a clone of `main`. |
| `bash codeo-container.sh issue <N> <branch>` | `codeo issue <N> [<branch>]` | Opens the issue container `codeo-<owner>-<N>`, a clone of `<branch>`. `/codeo:init` prints the number and the branch. `codeo issue <N> --container` forces a container when the saved default is a sandbox. |
| `bash codeo-container.sh shell home` or `shell <N>` | `codeo shell home` or `codeo shell <N> [--container\|--sandbox]` | Opens a shell in an existing container, in its clone folder. |

`home` and `issue` build the image the first time, run the container, clone the repository into it and run the start script. They print what `docker` prints, then the start script's lines: for an issue container `lock: took the lock for #<N> on <branch>`, and for both `devcontainer-start: ready`, or `devcontainer-start: TODO` lines for what is left. The first run usually lists the logins (GitHub, then Claude Code) as TODO lines: open `bash codeo-container.sh shell <home|N>` and run what each TODO says (for example `claude auth login`). Run `home` again on a running container and it creates nothing: it runs the start script again; on a stopped container it starts it first. `issue` on an existing `codeo-<owner>-<N>` refuses with `codeo-<owner>-<N> already exists`, and names the three ways on: `bash codeo-container.sh shell <N>` to enter it, `issue <N> <branch> --rebuild` to rebuild it, or removal (`docker rm -f codeo-<owner>-<N>; docker volume rm codeo-<owner>-<N>`, once `git status` in it shows nothing unpushed) to start from a fresh clone. It also refuses a clone that is on another branch than `<branch>`. To see the TODO list again, open `shell <N>` and run `bash .devcontainer/scripts/devcontainer-start.sh`.

`shell` starts a stopped container, sets the terminal's title once to `codeo [home]` or `codeo [#<N>]`, and opens a login `bash` in `/workspaces/codeo-home` or `/workspaces/codeo-<N>`. Start `claude` there. With no such container it prints `codeo-container: no container codeo-<owner>-<N>: create it with '...'` and exits 1. A bad argument prints the usage and exits 2.

```mermaid
sequenceDiagram
    participant H as Host script
    participant D as Docker
    participant C as Container
    H->>D: docker build codeo-dev:codeo-OWNER-N from the chosen build context
    H->>D: docker run codeo-OWNER-N with CODEO_CMD_MODE=1
    D->>C: create, volume codeo-OWNER-N on /workspaces
    H->>C: chown dev /workspaces, as root
    H->>C: git clone --branch branch into /workspaces/codeo-N, the clone folder
    H->>C: run devcontainer-start.sh with GIT_AUTHOR_NAME and GIT_AUTHOR_EMAIL
    C-->>H: lock: took the lock for #N on branch
    C-->>H: devcontainer-start: ready, or its TODO lines
    H->>C: shell N: docker exec a login bash in /workspaces/codeo-N
```

The container is the VS Code route's, with a 4 GB memory cap, and these differ:

- The name, the volume and the credential volumes carry the owner: the container and its `/workspaces` volume are `codeo-<owner>-<N>`, the image is `codeo-dev:codeo-<owner>-<N>`, and the credentials live in `codeo-gh-<owner>` and `codeo-git-<owner>`, one pair per owner. The VS Code route's container is named by its folder and uses the shared `codeo-gh` and `codeo-git` volumes (see *Opening a container*).
- Every newly created container starts with empty `codeo-gh-<owner>` and `codeo-git-<owner>` volumes, so `gh auth login` and the git identity are set up in it once. An image is reused only for the owner and repository that built it: it carries `codeo.owner` and `codeo.repo` labels, and an image with other values, or with neither, is rebuilt.

- The hostname is the container's name, so the prompt reads `dev@codeo-<owner>-<N>`. The VS Code route sets none.
- The container runs with `--init`, which the VS Code route does not set.
- The script sets `CODEO_CMD_MODE`. The start script then writes no `.vscode/settings.json`, because no VS Code is there to name; `codeo open` and the image label's `postAttachCommand` write the window title instead (see *Opening a container in VS Code*). It does not wait for a host `~/.gitconfig`, because none is copied in.
- The git identity comes from the host's `git config --global user.name` and `--global user.email` (read only where git is usable: on a Mac, once `xcode-select -p` succeeds, so the Command Line Tools install dialog never opens; a repository's own setting is never used), else from `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL` in the host's environment, each on its own. They are passed to the start script's run only, as `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL`, so the start script's seeding applies: it fills a key the container's `codeo-git-<owner>` volume lacks and never overwrites one it has.
- Claude Code's login and sessions live on the container's own volume, at `/workspaces/.claude` (`CLAUDE_CONFIG_DIR`). A rebuild keeps them. `docker volume rm codeo-<owner>-<N>` removes them.
- The terminal's title is set once by `shell`, and the prompt `dev@codeo-<owner>-<N>` names the terminal after that. The session title is set by the same hook as in VS Code: `<window title> · <NN>-<id8>` (`<id8>` is the first eight characters of the session id), for example `codeo [home] · 1A-2cb71525`. `<NN>` is a two-digit hex count per container that goes up by one for each new session id (a fresh start, `/clear`, a fork); a resume keeps its number, and after `FF` it is `00`. The count lives in the clone's git directory (`codeo/session-seq`), so it survives a restart, starts at `00` in a fresh clone, and is not shared between the home container and an issue container. A `/rename`d title is left alone, an old `<window title> · <id8>` title is moved to the new shape, and when the counter cannot be used a session with no number of its own (an inherited one from another session does not count) gets the old shape, `<window title> · <id8>`, while one that already carries its own number keeps it.

Three variables change where the script reads from, and `CODEO_SBX` picks the sbx program:

| Variable | Meaning |
|---|---|
| `CODEO_REPO_URL` | The repository to build from and clone. When it is set, the build uses the remote unless `CODEO_CONTEXT` is set. Default `https://github.com/kbajpai/codeo.git`. |
| `CODEO_CONTEXT` | The `.devcontainer` directory to build the image from. It overrides the local checkout and the remote (see *Which Dockerfile a build uses*); the repository is still cloned from `CODEO_REPO_URL`. With the `codeo` command a relative path is read against the directory `codeo` was started in. |
| `CODEO_CHECKOUT` | The root of the local clone whose `.devcontainer` the image is built from; else the clone the script sits in. `codeo` always sets it (to the clone it was started in, when that clone qualifies) or unsets it, so a value exported by hand counts only when the script is run directly. |
| `CODEO_SBX` | The sbx program `codeo list`, `codeo shell`, `codeo open` and `codeo rm` ask whether a sandbox exists, and `codeo-sandbox.sh` runs; else `sbx`, else `sbx.exe`. |

### Which Dockerfile a build uses

The image build reads its context from the first of these that applies:

1. `CODEO_CONTEXT`, when it is set.
2. The `.devcontainer` directory of the local checkout, when `CODEO_REPO_URL` is not set and a `Dockerfile` is in that directory. The checkout must also be on the branch being built, the base branch for `home` and the issue's branch for `issue`, and git must be usable.
3. The remote, `<repo URL>#<ref>:.devcontainer`.

The local checkout is the clone in `CODEO_CHECKOUT`, else the clone the script sits in, so `bash .devcontainer/codeo-container.sh home --rebuild` run from a clone builds from that clone. `codeo` sets `CODEO_CHECKOUT` to the clone it was started in when that clone's `origin` is this repository and it has a `.devcontainer/Dockerfile`. The working tree is used as it is, uncommitted edits included. On another branch, on a detached HEAD or without usable git, both commands build that branch from the remote and say why. To build a Dockerfile from another branch on purpose, set `CODEO_CONTEXT`.

```mermaid
flowchart TD
    A[build the image] --> B{CODEO_CONTEXT set?}
    B -- yes --> C[build from CODEO_CONTEXT]
    B -- no --> D{CODEO_REPO_URL set?}
    D -- yes --> R[build from the remote]
    D -- no --> E{Dockerfile in the local checkout's .devcontainer?}
    E -- no --> R
    E -- yes --> G{git usable?}
    G -- no --> R
    G -- yes --> F{checkout on the branch being built? base branch for home, the issue's branch for issue}
    F -- no --> R
    F -- yes --> L[build from the local checkout]
```

When a build runs, the script prints one line on stderr naming the source and the reason, and an image that already exists is still reused without `--rebuild`:

```text
codeo-container: building codeo-dev:codeo-me-home from /home/me/src/codeo/.devcontainer (the local checkout)
```

The reason is one of:

- `CODEO_CONTEXT`
- `the local checkout`
- `the remote: CODEO_REPO_URL is set`
- `the remote: no local checkout`
- `the remote branch <ref>: the local checkout is on <branch>`, where `<branch>` is `(no branch)` on a detached HEAD or outside a work tree
- `the remote branch <ref>: git is not usable, so the local checkout's branch is unknown`

### What the image records

Every image `codeo-container.sh` builds carries two labels, so a container can tell whether its Dockerfile is the one in its clone:

| Label | Value |
|---|---|
| `codeo.dockerfile.sha256` | The SHA-256 of the Dockerfile the image was built from, with carriage returns removed, so a CRLF and an LF checkout give the same hash. The label is left off when the build context's Dockerfile could not be read (a failed fetch of the remote, a `CODEO_CONTEXT` that is not a directory). |
| `codeo.ref` | The commit the build context came from. For a local checkout or `CODEO_CONTEXT` in a Git work tree it is `git rev-parse HEAD`, with `-dirty` appended when that directory has uncommitted changes. For the remote it is the commit `git ls-remote` reports for the branch, read just before the fetch, so a branch that moves in between is labelled with a commit other than the one built; the Dockerfile hash is always of what was built. It is `unknown` when Git is not usable, the context is in no Git work tree, or the remote would ask for a credential. The ssh command that lookup runs is `GIT_SSH_COMMAND`, else `core.sshCommand`, else `ssh`, with prompts off; with only `GIT_SSH` set the script cannot turn ssh's prompts off. |

The hash is of the Dockerfile that went into the image, whichever of the three sources the build used. For a local checkout or `CODEO_CONTEXT` the script hashes the Dockerfile in that directory. For the remote it fetches first: Docker exports the remote `.devcontainer` into a temporary directory, the script hashes the Dockerfile there and builds from that directory, so the hash is of exactly what was built. When the fetch fails, the script prints `codeo-container: note: could not fetch <remote>; building from the remote, the image will carry no Dockerfile hash`, builds from the remote as it would without the fetch, and the image carries `codeo.ref` only. When the export succeeds but holds no Dockerfile (a `.dockerignore` can exclude it), the note is `codeo-container: note: the fetched <remote> holds no Dockerfile (a .dockerignore may exclude it); building from the remote, the image will carry no Dockerfile hash`. An engine that cannot export a build context (the legacy builder, with no `-o type=local`) gives every remote build no hash, so the check reads `unverifiable` there and cannot report a mismatch; a build from a local checkout or `CODEO_CONTEXT` records the hash. The temporary directory is removed when the build ends, fails or is interrupted.

After a build the script prints one line on stderr with the first 12 characters of each value (`unknown` when there is no hash):

```text
codeo-container: built from 3f9c2ab41d07, Dockerfile 9be1a7c04d52
```

A dirty commit keeps its suffix (`built from 3f9c2ab41d07-dirty, …`). An image that already exists is reused without a build and without the line.

Just before `docker run` the script reads the two labels back from the image and starts the container with them as environment variables, empty for a label the image lacks. The environment is fixed when the container is created, as the image is, so the two cannot drift apart:

| Variable | Value |
|---|---|
| `CODEO_IMAGE_DOCKERFILE_SHA256` | The image's `codeo.dockerfile.sha256`, all 64 characters. |
| `CODEO_IMAGE_REF` | The image's `codeo.ref`. |

`image-check.sh` compares the recorded hash with the hash of `.devcontainer/Dockerfile` in the clone, with carriage returns removed. The start script runs it when the container is created (see *What the start script does*), and `/codeo:doctor` runs it as its `image` check, only inside a container and outside a sandbox. The script prints one line, `<state>: <text>`, and exits 0:

| State | When | Start script | `/codeo:doctor` | What to do |
|---|---|---|---|---|
| `match` | The two hashes are equal. | Says nothing. | `ok image: the Dockerfile matches the image's (<hash12>, built from <ref>)` | Nothing. |
| `mismatch` | Both are known and differ. | Lists a TODO naming both hashes and the rebuild command. | `fail image: …`, the same text. | Rebuild the container with the command named: `codeo home --rebuild` when the clone folder ends in `-home`, `codeo issue <N> --container --rebuild` when it ends in `-<N>`, and `codeo home --rebuild, or codeo issue <N> --container --rebuild in an issue container` otherwise. A worktree inside the container gets the container's own command, named from the main work tree's folder. The rebuild runs on the host and builds from the source *Which Dockerfile a build uses* gives (`CODEO_CONTEXT`, the host checkout's working tree, or the remote branch), never from the container's clone. It replaces the record, and clears the mismatch only when that source holds the same Dockerfile as the clone (see below the table). |
| `unverifiable` | A launcher built the image but it records no Dockerfile hash: a container whose image carries no record, or a build whose fetch failed or whose export held no Dockerfile. | Lists a TODO that begins `the image cannot be checked against this clone's Dockerfile:` and says a rebuild adds the record. | `ok image: cannot verify, the image records no Dockerfile hash: a rebuild adds the record (<command>)`. | Rebuild when you want the check; the check sees nothing wrong. |
| `other-route` | `CODEO_CMD_MODE` is empty (VS Code built the image) or the sandbox marker is present. | Says nothing. | `ok image: cannot verify, this image was not built by codeo-container.sh` (not in a sandbox, which gets no row) | Nothing: the image carries no record. In VS Code, run **Dev Containers: Rebuild Container** after a Dockerfile change. |
| `no-dockerfile` | The clone has no `.devcontainer/Dockerfile`. | Says nothing. | No row. | Nothing. |

Only a mismatch fails the doctor check. A container keeps the record it was created with, and a rebuild replaces it.

A rebuild clears the mismatch only when its build source holds the same Dockerfile as the clone. When the mismatch stays, one side holds a Dockerfile change the other does not:

- **The clone holds a change the build source does not** (an edit made in the container, or a commit that is not pushed). Commit and push it, pull it into the host checkout when the build uses one, then rebuild. Or discard the change in the clone, which clears the mismatch with no rebuild.
- **The build source holds a change the clone does not.** Three sources can:
  - *Uncommitted Dockerfile edits in the host checkout.* The build reads the working tree as it is, so committing them on the host changes the `codeo.ref` label and not the hash. Discard them and rebuild; or commit and push them and pull them into the clone, which clears the mismatch with no rebuild.
  - *A build source on another branch than the clone*: a `CODEO_CONTEXT` that points at another branch's Dockerfile. A host checkout on another branch is not used (`home` builds locally only from the base branch, `issue` only from the issue's branch; otherwise both build that branch from the remote), so the case is `CODEO_CONTEXT`. Unset it, or point it at a checkout on the clone's branch, and rebuild.
  - *A remote branch ahead of the clone*, when the build reads the remote. Pull in the clone, which clears the mismatch with no rebuild.

With `CODEO_CONTEXT` set, the build source is that directory alone: point it at a `.devcontainer` that holds the clone's Dockerfile, or unset it, then rebuild.

```mermaid
sequenceDiagram
    participant H as codeo-container.sh (host)
    participant D as Docker
    participant C as container
    H->>D: remote only: export .devcontainer, hash its Dockerfile
    H->>D: docker build --label codeo.dockerfile.sha256 --label codeo.ref
    H-->>H: print "built from <commit>, Dockerfile <hash>"
    H->>D: docker image inspect (read the two labels)
    H->>D: docker run -e CODEO_IMAGE_DOCKERFILE_SHA256 -e CODEO_IMAGE_REF
    C->>C: image-check.sh hashes .devcontainer/Dockerfile and compares
    C-->>C: devcontainer-start.sh: TODO on mismatch or unverifiable
    C-->>C: doctor.sh: image row
```

## Opening a container in VS Code

`codeo open home` and `codeo open <N>` attach VS Code to the container at its clone folder, `/workspaces/codeo-<N>`, in one window load. `codeo open` applies the same ownership gate and `--override <words>` record as `codeo shell`, starts a stopped container, and refuses a container on a remote pool host with one line of its own, printed after any `skipped <host>: did not answer` line the pool lookup prints.

```mermaid
sequenceDiagram
    participant U as engineer (terminal)
    participant C as codeo
    participant S as codeo-container.sh open
    participant D as docker
    participant V as code (VS Code CLI)
    U->>C: codeo open 379
    C->>C: pool_holder (remote host: one line, stop)
    C->>S: open 379 [--override words]
    S->>D: owner_gate, docker start if stopped
    S->>D: exec window-title.sh in /workspaces/codeo-379
    S->>V: --folder-uri vscode-remote://attached-container+hex[@ssh-remote+host]/workspaces/codeo-379
    V->>D: attach; read devcontainer.metadata (extensions, settings, postAttachCommand)
```

- The VS Code program is `CODEO_CODE`, else `code` on `PATH`; with neither, `open` prints a message naming the container and the folder and exits 1, after it has started a stopped container, recorded any `--override` and written the window title.
- In an SSH session (`SSH_CONNECTION` set) the URI carries `@ssh-remote+<host>`, where `<host>` is `CODEO_SSH_HOST`, which must then be set whenever a VS Code program is found: with it unset, or holding anything but letters, digits, `.`, `_` and `-`, `open` prints one line and launches nothing.
- `codeo-container.sh` builds each image with a `devcontainer.metadata` label made from the clone's `devcontainer.json` (read by `jq` inside the new image): `remoteUser`, `workspaceFolder`, the extensions, the settings, and a `postAttachCommand` that runs `window-title.sh`. An attach reads it, so VS Code installs the extensions and applies the settings. When `jq` cannot read the file, the build goes on with one note and no label.
- A container built before the label existed has none: `open` still opens it and prints one note naming `codeo issue <N> --rebuild` (`codeo home --rebuild` for home).
- Workspace Trust is not changed: VS Code asks once for each new container.
- Nothing is shared between owners, and no `.vscode-server` volume is kept.

## Installing the `codeo` command

`codeo` is a host command that wraps `codeo-container.sh` and `codeo-sandbox.sh`, so `codeo issue 133` replaces `bash codeo-container.sh issue 133 <branch>` and finds the branch itself. It is one bash script, `.devcontainer/codeo`. The host is Linux or macOS with bash 4.3 or later, `curl`, `git` and `flock` (util-linux on Linux, `brew install flock` on macOS); a sandbox needs Linux, macOS or WSL2 (`.sbx/README.md`). `docker` and `sbx` are each optional, and a missing one counts as none of that kind.

Install it once:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --cli-only
```

`install.sh` downloads every file into a temporary directory, checks each against the release's `SHA256SUMS`, and only then moves them into place, so a refused or failed download changes nothing; the one exception is a man page, `codeo-serve.sh` or `codeo-pool.sh` that the release does not have (HTTP 404), which is skipped with a note while the rest installs, and a completion that cannot be generated is a note and the run goes on. The installer writes the two completion scripts that `codeo completion bash` and `codeo completion zsh` print, creating their directories, to `~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo`; bash-completion 2.8 or later loads the bash file by itself when `BASH_COMPLETION_USER_DIR` is unset and `XDG_DATA_HOME` is unset or `~/.local/share` (for any other setup, such as Homebrew's bash-completion 1.x or a custom `XDG_DATA_HOME`, add `source ~/.local/share/bash-completion/completions/codeo` to `~/.bashrc`), and zsh needs `fpath=(~/.local/share/zsh/site-functions $fpath)` in `~/.zshrc` before any `compinit` already in it, followed by `autoload -U compinit && compinit` only when `~/.zshrc` has none. It puts the manual page at `~/.local/share/man/man1/codeo.1`, and `man codeo` shows it when `man` is installed and looks in that directory; when it does not find the page, add `$HOME/.local/share/man` to `MANPATH`, as the [quick start](../docs/quickstart.md#3-install-the-codeo-command) shows. When `~/.local/bin` is not on `PATH`, `codeo help` and `codeo --help` end with the one line to add to the shell profile: `export PATH="$HOME/.local/bin:$PATH"`. `codeo` never edits a shell profile.

`~/codeo` (`CODEO_HOME`) holds what `codeo` keeps: the six scripts `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh` and `codeo-pool.sh`, the pool file `pool.conf` when there is a pool, the sandbox clones `codeo-<N>`, the saved default kind in `default`, and a blob-less bare clone `.lookup.git` used to find branches. `codeo` makes `~/codeo` and downloads a missing script the first time a command needs it (`codeo-serve.sh` and `codeo-pool.sh` only for `codeo serve`, and `codeo-pool.sh` alone for `serve add`, `remove` and `hosts`; no other command fetches them, so a host that never runs the pool or the service keeps neither), then runs the scripts from there, so the commands need no particular working directory. Each download goes to a temporary file of its own in `~/codeo` and is renamed into place, and the scripts it installs are made executable. Every file download `codeo` makes waits at most 10 seconds to connect and 60 seconds in all. The lookup clone `.lookup.git` is made in a temporary directory and renamed into place, and every branch lookup runs under an exclusive `flock` on `~/codeo/.lookup.lock`, so two first-use commands started together are safe: the scripts and the lookup clone are complete whichever finishes first, and the clone is made once. When `CODEO_HOME` is unset and `~/codeo` is a git checkout (what `git clone` of this repository makes there), `codeo` stops with one line that asks for `CODEO_HOME` to name the directory it should keep its files in, and writes nothing. That covers the commands that read the home directory: `home`, `issue`, `shell`, `open`, `list`, `default`, `update`, `go`, and the sandbox forms of `rm` and `done`. `help` and a usage error never read it, so they go ahead. `rm` of a container reads `~/codeo` only to fetch a missing `codeo-track.sh` and never stops over it. The one usage error that needs the kind (`--rebuild` for a sandbox) reads the home directory only for the saved default, so the stop comes first only when neither `--container` nor `--sandbox` is given. A relative `CODEO_HOME`, `CODEO_CONTEXT` or `CODEO_SBX_IMAGE`, and a `CODEO_SBX` that holds a `/`, are read against the directory `codeo` was started in, so a later `cd` inside `codeo` cannot change what it names; a `CODEO_SBX` with no `/` is a program name and stays one. `CODEO_RAW_URL` names another base URL to download from (default `https://raw.githubusercontent.com/kbajpai/codeo/main`), and `CODEO_REPO_URL` another repository (default `https://github.com/kbajpai/codeo.git`).

Ask `codeo` for help three ways: `codeo --help` (or `codeo -h`) prints the overview and lists every command, `codeo <command> --help` prints one command's help, and `codeo help <command>` prints the same page. Each page has seven sections: NAME, SYNOPSIS, DESCRIPTION, OPTIONS, EXIT STATUS, ENVIRONMENT and EXAMPLES. The manual page describes the same commands in a separately written summary (with COMMANDS, FILES and SEE ALSO sections): after the install line above, `man codeo` opens it where `man` finds the page (see the `MANPATH` note in *Installing the `codeo` command*). The commands are in the table below, each with its kind flag `[--container|--sandbox]` where it takes one; `codeo --help` is the authoritative list.

`codeo update` downloads the newest `codeo`, its six scripts (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh` and `codeo-pool.sh`) and its man page `codeo.1` from the highest release tag of the codeo repository (`vX.Y.Z`, read with `git ls-remote --tags` from `CODEO_REPO_URL`), never from `main`, when it runs as codeo's own command; `codeo update --version <tag>` (`v1.0.13` or `1.0.13`) picks another release there, and an unknown tag is an error. A tag older than the pool or the service, which has no `codeo-serve.sh` or `codeo-pool.sh` (a `404` for either), does not fail the run: `codeo: <script> is not in <tag>; the installed one is kept` is printed and the installed copy stays; any other failure to download them still ends with `nothing changed`. The command of any other project, which carries that project's codename and repository, downloads from the project's base branch (`main` unless the project sets another) instead, looks up no tag and refuses `--version` with `codeo: this project does not publish codeo releases; --version is for codeo's own command` (exit 2); everything else below is the same for both. Every download is checked against the release's `SHA256SUMS`: a hash that does not match, or a file the sums leave out, is refused, and only a `404` means a release publishes no `SHA256SUMS` (an older one): `codeo update` then prints one `codeo: note: this release publishes no SHA256SUMS; the downloads were not verified` line on stderr and carries on. A project that downloads from its base branch prints no note. A `SHA256SUMS` that project does serve is enforced the same way. Any other status, a timeout or any other failure to fetch `SHA256SUMS` is refused with `codeo: could not fetch SHA256SUMS: <HTTP 500 | timed out | curl exit N>; nothing changed` and exit 1, `--check` included. With `CODEO_RAW_URL` set, `SHA256SUMS` is not fetched and one `codeo: note: CODEO_RAW_URL is set; the downloads were not verified` line is printed. Every file download waits at most 10 seconds to connect and 60 seconds in all. The downloads go into a temporary directory inside `~/codeo`; each script must be non-empty and start with `#!`, and the man page must be non-empty and start with `.`. Only then are the files moved over the installed ones (the man page to `~/.local/share/man/man1/codeo.1`), `codeo` last, as one step: a failed download, check or verification removes the temporary directory and changes nothing installed, and a move that fails puts the files already moved back, so nothing changes (an interrupt during the install, inside a move too, restores everything and exits 130, or 143 for SIGTERM; one before the install exits the same way with nothing installed, and one after it keeps the new files), and only when a file cannot be put back does the error name which files are new and which are still old (running `codeo update` again finishes it). The man page is the one part whose own problems do not fail the update: when it cannot be downloaded, is not a man page or cannot be written, `codeo update` prints one `codeo: note: ...; the man page was not updated` line on stderr and finishes the rest; a man page whose hash does not match `SHA256SUMS`, or that the sums omit, is refused like any other file. `codeo update` also writes the two completion files, `~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo`, by running the newly installed `codeo` (`codeo completion bash` and `codeo completion zsh`), only when a file is missing or differs from the generated one, so a host that is current prints nothing about them; a problem with one is one `codeo: note: ...; the <shell> completion was not updated` line on stderr and the update goes on, and `--check` writes neither. `codeo update` overwrites the installed `codeo` and its six scripts in `~/codeo`, including any hand edits made to them. The output is apt-style, one line per file in the order `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo`, `codeo.1`: `Get:<N> <file> [<size>]` for a file that is written and `Hit:<N> <file>` for one identical to the installed file, then `Fetched <n> files (<size>) in <s>s` (the `Get` files only) and `codeo v<old> → v<new>` (`codeo v<new> (files refreshed)` when the version is equal and a file differs). A completion that is written adds `installing <shell> completion` and `installed <shell> completion` lines (bash first, then zsh) after the version line and before the plugin line; none is printed for an identical one. When every file is a `Hit`, it prints `codeo is already the newest version (v<new>).` (followed by the completion lines when one is written) and exits 0. In codeo's own repository, a host that runs a newer version than the highest release is moved back to that release, as `--version` would; an adopted project has no releases and follows its base branch. Run from a project with a plugin or a `plugin.ref`, a last line `codeo: this host command is v<new> and the installed plugin is v<p> ...; see docs/updating.md` appears when either differs from the new host version: `codeo update` moves the host command only, and the plugin moves with `install.sh`. The plugin version is read from the plugin registry (or `$CODEO_ROOT`), never from a script of the project: `update` runs nothing under the current directory. `-q` (`--quiet`) prints only errors, notes included (the completion notes too). `--color=auto|always|never` colours the `Get`, `Hit` and version lines; `auto` colours a terminal and not a pipe, and `NO_COLOR` turns `auto` off. `--dry-run` and `--check` are one option: they download and verify as above, print `Would get:<N> <file> [<size>]` for each file that differs or is missing and `Hit:<N> <file>` for the rest, then `Would fetch <n> files (<size>)`, the version line and `<n> files would change; run codeo update`, and write nothing (when the eight files are identical, `--check` also lists `Would install <shell> completion` for a completion that is missing or differs, and exits 100): no installed file, no `~/codeo` and no man directory is created or touched, and the temporary directory under `${TMPDIR:-/tmp}` is removed. `--check` exits 100 when an update would change anything (a newer release, the same version with a differing file, a missing or differing completion, or, in codeo's own repository, a host ahead of the latest release, which update moves back) and 0 when nothing differs; it compares the completions only when the eight files are identical. `CODEO_RAW_URL` names the whole base the eight files are fetched from: no release is looked up, `SHA256SUMS` is not checked, and `--version` with it is a usage error. An installed `codeo` that predates the man page does not fetch it during that update; the new `codeo` it leaves behind carries a copy of the page, and the first `codeo` command you run afterwards (any command except `update`) writes it to `~/.local/share/man/man1/codeo.1` when nothing is there, without a message and without touching a page that exists. So one `codeo update` is enough. `codeo --version` (or `-v`) prints `codeo <version>` from the constant `CODEO_VERSION` in the command itself, without a call to any other program.

| Command | Long form | What it does |
|---|---|---|
| `codeo home [--rebuild]` | `bash codeo-container.sh home [--rebuild]` | Opens the home container; controller or unconfigured host only. |
| `codeo issue <N> [<branch>] [--rebuild] [--container\|--sandbox] [--yes] [--override <words>]` | `bash codeo-container.sh issue <N> <branch> [--rebuild] [--yes] [--override <words>]` | Opens the issue container `codeo-<owner>-<N>`, or the issue's sandbox with `--sandbox` or when the saved default is a sandbox. |
| `codeo shell home` or `codeo shell <N> [--container\|--sandbox] [--override <words>]` | `bash codeo-container.sh shell home` or `shell <N> [--override <words>]` | Opens a shell in the home container, or in the issue's container or sandbox. |
| `codeo open home` or `codeo open <N> [--container\|--sandbox] [--override <words>]` | `bash codeo-container.sh open home` or `open <N> [--override <words>]`; `bash codeo-sandbox.sh open <N>` | Opens the home container, or the issue's container or sandbox, in VS Code; a container opens attached, at its clone folder, in one window load. |
| `codeo list` | none | Lists your issue containers, any container with no owner label (kind `unowned`), and the sandboxes; not another owner's containers. Needs `gh` signed in. |
| `codeo rm <N> [--force] [--container\|--sandbox] [--override <words>]` | `docker rm -f codeo-<owner>-<N>; docker volume rm codeo-<owner>-<N>` | Removes the issue's container after an ownership check and a safe check (see *Removing a finished container*). |
| `codeo go <N> [--container\|--sandbox] [--yes]` | none | Starts issue N, a Ready one, from the home container and starts its container on the next pool host (or this machine); prints `container:`, `branch:` and `host:` (see *Starting and finishing an issue with one command*). |
| `codeo done <N> [--container\|--sandbox]` | none | Proves issue N finished in the home container, then removes its container with the safe `codeo rm`. |
| `codeo default [container\|sandbox]` | none | Shows the saved default kind for `codeo issue`, or saves one. |
| `codeo gate run <PR#> [--dry-run\|--no-merge]`, `codeo gate next\|watch\|status\|settings` | none | Runs the codeo plugin's `scripts/gate.sh` (found through `CODEO_ROOT`, else the plugin registry) with the arguments unchanged: a local, serialized merge queue that validates a pull request against a trial merge with `origin/main` on this machine and merges it. It exits with the status of `gate.sh` (`0`, `1`, `2`, `3`, `4` or `75`), and with `1` when no plugin is found. |
| `codeo update`, `codeo help [<command>]`, `codeo --version`, `codeo completion bash|zsh` | none | Update the command, the scripts, the man page and the completions from the newest release (codeo's own repository) or the base branch (any other project) (`--version <tag>`, `-q`, `--color=when`, `--check` to list what would change and exit 100 without writing); print the help; print the command's version. |

With no `<branch>`, `codeo issue <N>` looks for the branch that holds `.codeo/<N>/init.md` on origin: it fetches `.lookup.git` on every lookup and tests each origin branch. One match is the branch. With none, or with several, it prints one line naming what it found, asks for `codeo issue <N> <branch>` and starts nothing. `issue` starts a container or a sandbox: the flag `[--container|--sandbox]` says which, else the saved default in `~/codeo/default` (`codeo default container` or `codeo default sandbox` saves it, `codeo default` shows it, and a container is the default when none is saved; when `codeo default <kind>` cannot create the directory it keeps the file in, it prints one line, `codeo: could not create <dir>`, and exits 1). `--rebuild` is a usage error when the kind is a sandbox, whether by flag or by the saved default; the usage message says why. `shell`, `open` and `rm` look at the host instead: a Docker container (`codeo-<owner>-<N>`, or the legacy name `codeo-<N>` of a container made before owners) and an sbx sandbox `codeo-<N>`. When only one exists it is used. When `docker` or `sbx` fails to list, `codeo` warns on stderr and, unless `--container` or `--sandbox` names the kind, stops with one line asking for the flag, because the other kind may hold `codeo-<N>`; nothing runs. With neither, `codeo` prints one line naming `codeo issue <N>` and exits 1; with both, it prints one line and `--container` or `--sandbox` picks. `.sbx/README.md` describes the sandbox side. On a controller with a pool (`pool.conf` in the serve home), `codeo issue <N>` for a container starts it on this machine and says so with `codeo: note: starting on this machine; codeo go <N> or /codeo:init starts it on a pool host` on stderr; when a pool host already holds the container it starts nothing and stops with `codeo: issue: #<N>'s container is on <host>; enter it with codeo shell <N>`.

`codeo list` prints one row per issue container (yours, and any with no owner label, shown as `unowned`) or sandbox, containers first, each kind by number: `#<N>  <kind>  <state>  <branch>`. The state of a container is `running`, `paused`, `restarting` or `stopped`, and of a sandbox `running`, `detached` or `stopped`. The branch is read from the running container or from the sandbox's clone in `~/codeo`, and is `-` for a stopped container or a sandbox with no clone. `list` starts nothing. When an installed program fails to list, `codeo list` prints a warning on stderr, still prints what the other program shows, withholds `no issue containers or sandboxes` and exits 1. With nothing to list it prints `no issue containers or sandboxes`; with neither `docker` nor `sbx` installed it says so and exits 1.

A bad or missing argument, or an unknown command, prints the short usage on stderr, followed by a `Try 'codeo <command> --help'` line naming the command's own help (`Try 'codeo --help'` when the command has no help page of its own: an unknown command, none, or `--version`, which is not a command, or `help` followed by extra words), and exits 2 without running `docker`, `sbx`, `git`, `curl` or a script. Otherwise, for the commands that run a script (`home`, `issue`, `shell`, `open`, and `rm` of a sandbox), the exit status is the called script's. `--help` exits 0 and runs nothing; see *Help, exit codes and the manual* below.

### Help, exit codes and the manual

Every tool answers `-h` and `--help`: `codeo`, the six scripts (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh`, `codeo-pool.sh`) and `install.sh`. The help goes to stdout and the exit status is 0; nothing else runs and nothing is checked first. For `codeo`, `--help` or `-h` among a command's arguments, before any `--`, prints that command's help, so `codeo rm --help`, `codeo help rm` and `man codeo` describe the same command and `codeo rm 42 --help` removes nothing.

A bad or missing argument, or an unknown command, prints a short usage on stderr, then one line `Try '<tool> --help' for more information.` (for `codeo`, `Try 'codeo <command> --help'` when the command has a help page of its own), exits 2 and runs nothing. `codeo -h extra`, `codeo help rm --help` and `codeo help -- rm` are usage errors too, as `codeo` takes no other argument after `-h` and `help` takes one command name; `install.sh -h x` prints its help and exits 0. For `codeo` the usage is the SYNOPSIS line of the command being run, not the whole help; the scripts print their own usage lines: `codeo-container.sh` its three command lines, `codeo-track.sh` the line of the subcommand run (and a `kinds:` line after `add` or `mark`, or when the subcommand is missing or unknown), `codeo-sandbox.sh` and `codeo-host.sh` one line each, `codeo-serve.sh` one usage line (`usage: codeo-serve.sh request|install|uninstall|check`), and `install.sh` an `install: usage:` line. `--` ends the options: an argument after it that begins with `-` is a usage error, and `--help` after a `--` is not a request for help.

```mermaid
flowchart TD
    A["codeo args"] --> B{first word}
    B -- none --> U["short usage, exit 2"]
    B -- "help [command] | -h alone | --help alone" --> H["help to stdout, exit 0"]
    B -- "-h or --help followed by more words" --> U
    B -- "--version | -v" --> V["codeo version, exit 0"]
    B -- known command --> D{"--help or -h before any --?"}
    B -- other --> U
    D -- yes --> HC["that command's help to stdout, exit 0, nothing run"]
    D -- no --> E{"after --: any argument starting with - ?"}
    E -- yes --> U
    E -- no --> F["validate arguments"]
    F -- bad --> U
    F -- ok --> G["run the command"]
```

The exit status follows one convention:

| Status | Meaning |
|---|---|
| 0 | Success, or a help page. |
| 1 | A refusal or a failed step, named on stderr in one `codeo: ...` line (`codeo list` prints what it can and exits 1 when `docker` or `sbx` fails to list). |
| 2 | A usage error. |
| 3, 4, 75 | `codeo gate`: the pull request head or `origin/main` moved during the run (3), an infrastructure failure (4), another run holds the lock (75). |
| 100 | `codeo update --check` (or `--dry-run`) found that an update would change something (a newer release, the same version with a differing file, a missing or differing completion, or, in codeo's own repository, a host ahead of the latest release, which update moves back); `0` means nothing differs. |
| 130, 143 | The command was interrupted by SIGINT or SIGTERM (`codeo rm` of a sandbox and `codeo update`; their EXIT STATUS says so). |
| the script's | For `home`, `issue`, `shell`, `open` and `rm` of a sandbox, the status of the script `codeo` runs; for `shell`, the status of the shell in the container. |

These variables change what the tools read or run. `codeo --help` lists them under ENVIRONMENT, and each command's help lists the ones it reads.

| Variable | Meaning |
|---|---|
| `CODEO_HOME` | The directory holding the scripts and the sandbox clones. Default `~/codeo`. |
| `CODEO_RAW_URL` | The whole base URL `codeo update` downloads the eight files from; no release is looked up and `SHA256SUMS` is not checked. |
| `CODEO_GATE_MAC_HOST` | The Mac `codeo gate` runs `tests/mac-check.sh` on over ssh; it overrides `gate.macHost`. |
| `CODEO_REPO_URL` | The repository `codeo` clones, records removals against and reads the release tags of `codeo update` from in codeo's own repository; the files come from `kbajpai/codeo` at that tag. |
| `CODEO_TRACK` | The tracker script `codeo rm` marks removals with. Default `$CODEO_HOME/codeo-track.sh` (`~/codeo/codeo-track.sh`); `codeo-container.sh` and `codeo-sandbox.sh`, run by hand, default to the `codeo-track.sh` beside them. |
| `CODEO_CONTEXT` | The `.devcontainer` directory of a local clone to build the image from (see the table in *Opening a container from the command line*). |
| `CODEO_SBX` | The sbx program to run. |
| `CODEO_SBX_IMAGE` | A file holding the one-line image pin a sandbox starts from, instead of `.sbx/claude-image` in the clone. |
| `CODEO_HOME_CLONE` | The home checkout `codeo go` and `codeo done` work in instead of the home container; the explicit fallback, which wins when it is set. |
| `CODEO_CODE` | The VS Code program `codeo open` runs, instead of `code`. |
| `CODEO_SSH_HOST` | The host name VS Code reaches this machine by. `codeo open` of a container uses it only in an SSH session (`SSH_CONNECTION` set), where it must be set whenever a VS Code program is found. |

`man codeo` prints one manual that describes the same commands, where `man` finds the page, and `codeo update` refreshes it. Any `codeo` command except `update` installs the page when it is missing, without a message and without touching a page that exists.

### Starting and finishing an issue with one command

`codeo go <N>` starts issue N and `codeo done <N>` removes its container when it is finished. Both run the project's scripts in the home container, `codeo-<owner>-home` (started when it is stopped, never rebuilt), so `go` needs no host clone and no host `claude` (the prerequisites are in the [quick start](../docs/quickstart.md#1-prerequisites)); `claude` runs in the home container. A worker refuses `codeo home`, `go` and `done` with `<command>: this host is a worker (<name>); run codeo <command> on the controller`, before the keychain check. The home is picked in this order: `CODEO_HOME_CLONE`, the explicit fallback, names a home clone and wins when it is set (its role, from `.devcontainer/scripts/role.sh`, must be `home`, else the command stops with `is not a codeo home checkout`); else the home container, when `docker ps -a` lists `codeo-<owner>-home` (or the legacy `codeo-home`); else the current directory, when its role is `home`. With none of the three, `go` stops at its `home` step and `done` stops with `codeo: <command>: no home container and no home checkout: run codeo home, sign in to claude in it with codeo shell home, then run this again`. A `docker` that is missing or does not answer counts as no container. On a clone as the home, the commands run in that clone and `go` needs `claude` on the host's `PATH` too. On macOS both run the keychain check first (see *The keychain over SSH on macOS*). A bad argument prints the usage and exits 2 before any other check.

```mermaid
flowchart TD
    A["codeo go N"] --> B{args ok?}
    B -- no --> U["usage, exit 2"]
    B -- yes --> K{keychain locked? macOS only}
    K -- locked --> KE[print unlock command, stop]
    K -- ok --> H{"home pick: CODEO_HOME_CLONE, else home container, else cwd home checkout"}
    H -- none --> HE["stop: go: home: no home container and no home checkout"]
    H -- found --> X{branch with init.md already on origin?}
    X -- yes --> XE["stop: codeo issue N or /codeo:init"]
    X -- no --> S{card status}
    S -- "Ready" --> L
    S -- "board not configured" --> L
    S -- "any other status" --> SE["stop: go: board: the card of #N is state, not Ready"]
    L["leases: notes on stderr for other issues' leases"] --> I
    I["init: CODEO_LAUNCH=caller claude -p /codeo:init #N --approved, run in the home"] --> D{run succeeded, no denials?}
    D -- no --> IE["stop: go: init: reason"]
    D -- yes --> V{one branch on origin?}
    V -- no --> VE["stop: go: verify: reason"]
    V -- yes --> P{kind}
    P -- container --> HL["home-launch.sh start N branch, in the home (pool round-robin)"]
    P -- sandbox --> CI["codeo issue N branch --sandbox"]
    HL -- "started on a host" --> O["print container, branch and host: name"]
    HL -- "no service (exit 3)" --> CI2["codeo issue N branch"]
    HL -- "refused or failed" --> CE["stop: go: container: reason"]
    CI --> O2["print container codeo-owner-N (sandbox codeo-N), branch and host: local"]
    CI2 --> O2
```

`codeo go` has eight steps, in this order: `keychain`, `home`, `branch`, `board`, `leases`, `init`, `verify` and `container`. Each failure after the keychain check starts with one line, `codeo: go: <step>: <reason>`, and the later steps do not run; when the headless run produced result text, the `init` and `verify` failures follow that line with the text, indented four spaces (a locked keychain prints the keychain section's own `codeo: the login keychain is locked` line, and a bad argument prints the usage). The `home` step picks the home as above, reads the installed plugin root there and creates the home directory (`CODEO_HOME`, default `$HOME/codeo`) when it is missing, then checks that `jq` is installed on the host and that `claude` is installed where the run happens (in the home container, a missing one stops it with `claude is not installed in the home container; run codeo home --rebuild`), before the board is read; it downloads none of the scripts into it, and the `container` step runs `codeo issue` where it needs to, which downloads any script that is missing. When the project has no board, `go` prints `codeo: note: go: board: not configured, skipped` on stderr and goes on. It starts a fresh issue only: when a branch on origin already holds `.codeo/<N>/init.md`, it stops at `branch` and names `codeo issue <N> <branch>` for a lost container and `/codeo:init #<N>` for a stashed workflow. `go` starts only a Ready issue and never writes to the board: a card in any other status stops it at `board` with `codeo: go: board: the card of #<N> is <state>, not <Ready>; nothing started: run /codeo:triage and mark it Ready`, where `<Ready>` is the board's configured Ready name (`board.statuses.ready`, default `Ready`) and `<state>` is the status the board script prints, except that `none` reads `not on the board` and `unset` reads `without a status`; `claude` is not started. A board read that fails stops it with `could not read the card of #<N>: <reason>`. The `leases` step prints one note on stderr for each lease of another issue, `codeo: note: #<M> holds <resource>` or `codeo: note: #<M> waits for <resource>`, and nothing when there are none; a failed read prints one `codeo: note: go: leases: could not read the leases: <reason>` and `go` carries on. The headless run is `env CODEO_LAUNCH=caller claude -p "/codeo:init #<N> --approved" --output-format json --permission-prompts none --allowedTools Skill Read Glob Grep Write Edit Bash`, started in the home. `CODEO_LAUNCH=caller` tells `home-launch.sh start` to leave the issue's container to the caller (it prints `home-launch: left to the caller` and exits 3), so `/codeo:init` pushes the branch and ends without starting the container, and nothing waits on the run's time limit for it. Nothing is asked of anyone: `--approved` is init's answer in advance to its confirmation gate, which it honours only when nothing in the issue's file is open, and a tool outside the allow-list is denied, not asked. When `claude` exits non-zero, the `init` line ends with the last line `claude` wrote to stderr, and with the home container a second line says `codeo: go: init: if claude is signed out, sign in with codeo shell home`. The run must report success with no permission denial, and exactly one origin branch must hold `.codeo/<N>/init.md` afterwards (the `verify` step). Then `go` starts the container itself, in the home: `home-launch.sh start <N> <branch>` picks the next healthy pool host in turn (or the one host) and prints `home-launch: started on <name>`. With no service it exits 3 and `go` runs `codeo issue <N> <branch>` on this machine, unless a pool host did not answer: `codeo issue` then refuses (a second container here could duplicate the one on that host), and `go` names the host and `codeo serve remove <name>`, which drops it from the pool; with `--sandbox`, or a saved sandbox default, `go` runs `codeo issue <N> <branch> --sandbox` and never calls it. A refusal or failure stops `go` at `container` with the reason and `the branch is pushed: retry with codeo issue <N> <branch>`. `go` then prints three lines on stdout and nothing else, in this order: `container: codeo-<owner>-<N>` (`sandbox: codeo-<N>` when the kind is a sandbox, from `--sandbox` or the saved default), `branch: <branch>` and `host: <name>`, the pool host's name, the address the service answers on for a single-host service (what `home-launch: started on <x>` prints, for example `host.docker.internal`), or `local` when the container or sandbox started on this machine without a service. Everything else it says, including the output of `codeo issue`, goes to stderr. The kind flag and `--yes` pass to `codeo issue`.

The allow-list is not a sandbox. It includes `Bash`, which runs unrestricted in the home with the engineer's credentials, and init reads the issue body, which is untrusted text. The engineer's own Claude settings (allow rules and `defaultMode`) also apply to the headless run, so it can reach more than the listed tools. In the home container the reach is the container's; with a clone as the home it is the host's. When the home is the current directory, `go` and `done` run its `.devcontainer/scripts/role.sh` and `codeo-root.sh` before the role is known, so run them only inside a checkout you trust. The home-checkout edit guard (`hooks/home-guard.sh`) is the only fence on what the run may change in the home. `--approved` covers init only (the branch, its push, the assignee and the card), not the plan or anything after it, and the engineer approves the issue number, not a draft they have read. The `claude` call has no timeout, so a hung call hangs `go`. The headless flags were checked against `claude --help`, and `CODEO_LIVE_CLAUDE=1 bash tests/codeo-command.test.sh` is how a host confirms them.

`codeo done <N>` runs `scripts/cleanup.sh prove <N>` in the home (after a `git fetch` there), which makes the proofs `/codeo:cleanup` makes for an issue (it is closed, its pull request is merged, its branch is gone from origin, no branch still carries its dossier, and it holds no lease). When one proof fails, `done` prints which and removes nothing. When all pass, it runs `codeo rm <N>`, the safe removal described in *Removing a finished container*; it never passes `--force`. The proofs and the record run in the home; the removal runs on the host that holds the container (this machine, or the pool host that holds it). After the removal `done` records it in the home (`cleanup.sh record <N>`, then `intake.sh commit cleanup`), so `/codeo:cleanup` stops listing the issue. When recording fails, `done` prints `codeo: warning: #<N> was removed but the removal was not recorded: <reason>` and still exits with the removal's status. After a container removed by hand, `done` stops at the removal and records nothing, so `/codeo:cleanup` still lists the issue until a record is made with `cleanup.sh record <N>`. Without a pool the message is `no container codeo-<N> found; nothing removed` with `--container`, and `no container or sandbox codeo-<N> found; start one with: codeo issue <N>` when no kind flag is given. With a pool the holder lookup comes first and finds no host with the container, so the message is `pool: no pool host holds #<N>` (followed by the names of hosts that did not answer, when there were any), and the exit status is 1; an issue that is a local sandbox with no kind flag still gets the second message above.

### The keychain over SSH on macOS

In an SSH session on a Mac the login keychain is locked, and Docker's credential helper `docker-credential-desktop` cannot read it. The image build of `codeo home` then stops with `error getting credentials` followed by `keychain cannot be accessed because the current session does not allow user interaction`. Unlock the keychain in that session, then run the command again:

```bash
security -v unlock-keychain ~/Library/Keychains/login.keychain-db
```

It asks for the login password. This is what `codeo home` showed over SSH. `codeo go` and `codeo done` run `security show-keychain-info ~/Library/Keychains/login.keychain-db` first, so a locked keychain stops them before any `git`, `gh`, `docker`, `claude` or `curl` call and prints the unlock command above. On a real Mac whose login keychain is locked (a session with no GUI), `codeo go` stops with that message. That a `codeo go` with an unlocked keychain passes the check is not verified on a real Mac.

The host service (see *Starting an issue's container from the home container*) never needs the keychain for its own image build. `codeo serve install` (and `codeo serve authorize`) on a Mac writes a Docker config, `~/codeo/docker-config/config.json`, and records it in `serve.conf`; a request run by `sshd` then uses it as `DOCKER_CONFIG`, so a pull or build of a public image calls no credential helper that could ask the locked keychain. The file has no `credsStore` and always holds a placeholder `auths` entry (`{"auths":{"codeo.invalid":{}}}`): a Docker config with no `credsStore`, no `credHelpers` and no `auths` makes the Docker CLI fall back to `docker-credential-osxkeychain`, which a locked keychain under `sshd` refuses even for a public image, and with the entry it does not. The file also lists `cliPluginsExtraDirs` for each of `~/.docker/cli-plugins`, Docker Desktop's `cli-plugins` directory (in `/Applications` or `~/Applications`) and Homebrew's `/opt/homebrew/lib/docker/cli-plugins` that exists, so buildx and compose stay available to the service; with none of them present the file is the `auths` entry alone. A directory whose path holds a space, a quote or another character `serve.conf` cannot record is left out, with a warning on stderr. A Mac whose config is `{}` or has no `auths` leaves Docker free to ask the keychain, and buildx can be missing under that config (Docker also searches its default directories, such as `/usr/local/lib/docker/cli-plugins`); `codeo serve check` says so with a `docker config: … has no "auths" …` line (and a `docker buildx: not found` line when buildx is missing), and `codeo serve install` rewrites the config on a controller. A worker is refused by `install`; there the fix is `codeo serve uninstall` on the worker, then `codeo serve remove <name>` and `codeo serve add` on the controller, as `check` names. An image from a private registry still needs credentials, so unlock the keychain as above before such a start.

## Starting an issue's container from the home container

The host is a Linux machine, a Mac or a WSL2 distribution that runs `sshd`; sandboxes are not covered. With it set up, `/codeo:init #<N>` run in the home container ends with the container `codeo-<owner>-<N>` running on the host and its lock taken, with no host terminal. The host's `sshd` is the service; nothing of codeo's listens on a port. `codeo serve install` on the host makes a key pair and adds one line to `~/.ssh/authorized_keys` that lets that key run only `codeo-serve.sh request`. The private key, the host's key and a small config sit on the Docker volume `codeo-serve-<owner>`, which only the home container `codeo-<owner>-home` mounts, read-only. When the serve directory (`CODEO_SERVE_HOME`, else `CODEO_HOME`) is not the default `~/codeo`, the volume name ends in `-` and the first eight hex characters of the SHA-256 of that directory's path (`codeo-serve-<owner>-<8 hex>`), so installs with different homes keep separate volumes and keys; `codeo home` mounts the volume of the home it runs with. Trailing slashes on the directory do not change the name. Without `shasum` or `sha256sum` such a name cannot be made and the command refuses. **Upgrading:** an install made before the name carried this suffix, with a `CODEO_HOME` or `CODEO_SERVE_HOME` other than the default, kept its key on the volume `codeo-serve-<owner>`; the new code looks for the suffixed name, so `codeo serve check` reports the volume missing and the pool sync stops with `cannot read the key on the volume; run codeo serve install first`. Run `codeo serve install` and then `codeo home --rebuild` (the home container must mount the new volume), and remove the orphaned old volume with `docker volume rm codeo-serve-<owner>` once no container uses it. An install with the default home is not affected. In the home container `scripts/home-launch.sh` makes the request over SSH to `host.docker.internal`. `CODEO_SERVE_DIR` is the directory in the home container that holds `client.conf` (or `pool.conf`), `id_ed25519` and `known_hosts` (`~/.config/codeo-serve`).

```mermaid
sequenceDiagram
    participant I as /codeo:init (home container)
    participant L as home-launch.sh
    participant S as host sshd (forced command)
    participant R as codeo-serve.sh request
    participant C as codeo-container.sh
    I->>L: start N branch
    L->>S: ssh -i key host "start N branch"
    S->>R: SSH_ORIGINAL_COMMAND (nothing else runs)
    R->>R: validate words, number, branch name
    R->>R: branch on origin holds .codeo/N/init.md?
    R->>C: issue N branch (stdin closed)
    C-->>R: build, run, clone, lock
    R-->>L: serve: started codeo-owner-N (exit 0)
    L-->>I: exit 0, or 3 = no service (print manual commands)
```

**Setup**, in this order, on the host (the platform notes follow the list):

1. Run `codeo update`: the launcher downloads only the scripts that are missing, so a host that set codeo up earlier keeps its old `codeo-container.sh`, and `codeo home --rebuild` (step 3) would then create the home container without the volume mount while `codeo serve check` still reports the volume present. For codeo's own command, `codeo update` refreshes the scripts. In another project, run `codeo update` and then `bash <plugin>/scripts/containers.sh --force`, and commit the refreshed managed files to the base branch before the rebuild: the rebuild builds from the base branch.
2. Add `openssh-client` to the `apt` line of the project's `.devcontainer/Dockerfile` and commit it to the base branch: the home image builds from that file, and refreshing the managed container files never rewrites it (the Dockerfile is a file the project owns), so a project that already has its Dockerfile gets no `ssh` until this edit.
3. Run `codeo home --rebuild` once: a home container without the volume mount or without `ssh` needs it, and a home container made by VS Code (named `codeo-home`, image `vsc-…`) needs it so that `codeo serve install` finds an image. A home container named `codeo-home` (made before containers had an owner) keeps that name; it was created without the volume mount, so the rebuild removes the old container, creates it again under the same name with the mount (the volumes are kept) and builds the image `codeo-dev:codeo-home`, named like the container it replaces. A home container named for its owner builds `codeo-dev:codeo-<owner>-home`. `codeo serve install` accepts either image, the owner-named one first.
4. Run `codeo serve install`. It needs `ssh-keygen`, `docker` and the host key of `sshd` (`/etc/ssh/ssh_host_ed25519_key.pub`). It writes the `authorized_keys` line, whose forced command carries the directory of `serve.conf` (`CODEO_SERVE_HOME=<dir>`, because `sshd` runs it without your environment), `serve.conf` in `~/codeo` (`repo_url`, `container_script`, `user`, `port`, `owner` and `name`, then `path`, `docker_host` and `docker_config` when there is something to record) and fills the volume `codeo-serve-<owner>`; a second run changes nothing, and a volume that exists but lost its key files is filled again. Another install on the same host (another project, or the same project with another `CODEO_HOME` or `CODEO_SERVE_HOME`) has its own line, told apart by the script path and the serve directory, and its own volume (see the volume name above); `install`, `uninstall` and `check` act on the line and the volume of the serve directory they run with and leave the others alone. The files on the volume belong to the UID of the home image's `dev` user (`id -u dev`, read when `install` runs; 1000 when it cannot be read), so the home container can read the key, and a later pool write keeps the UID the key file has. `codeo serve uninstall` removes the line, `serve.conf` and the volume; when a container (the home container) still uses the volume, Docker refuses to remove it, so uninstall empties it instead (the private key, `known_hosts` and `client.conf` are deleted); remove it with `docker volume rm` (the name `check` prints) after removing the home container. The owner is your GitHub login, read with `gh api user` when `install` runs, so `gh` must be signed in on the host then, and `serve.conf` records it as `owner=`. A request (`start`, `status`, `holds`) uses that recorded login, not `gh`, because `gh` often cannot be reached under `sshd`; `start` passes it to `codeo-container.sh issue <N> <branch>` with the internal option `--login-from-serve`, which makes the launcher read the login from `serve.conf` (in `CODEO_SERVE_HOME`, or `CODEO_HOME`, default `~/codeo`) instead of `gh`. With no login recorded a request is refused with `serve: no login recorded: run codeo serve install`. `codeo serve authorize` (which `codeo serve add` runs over `ssh`) keeps the recorded login, records the login `add` sends when there is none, and refuses, writing nothing, when the two differ or when there is neither. After you change the host's `gh` login, run `codeo serve install` again. `CODEO_OWNER` is neither read nor passed on. The container is the one `codeo issue <N>` would start for you. After you change `CODEO_SERVE_PORT`, or after the host's `sshd` host key changes, run `codeo serve uninstall` and then `codeo serve install`, so the settings the volume holds (the port and the host key) are written again.
5. `sshd` must be running and reachable from containers at the Docker gateway address (`host.docker.internal` resolves to it). A host firewall can block it; `CODEO_SERVE_PORT` names a port other than 22.
6. Make sure `gh` works under `sshd`: every start runs the tracker's `confirm` step on the host, which asks `gh`. Log in to the host with `ssh` as you would from another machine and run `gh auth status` in that login shell; it must show you signed in. Where `gh` keeps its token in a keyring (the default on macOS and on a desktop Linux), a session under `sshd` cannot read it and every start fails with `serve: failed: track: …`; run `gh auth login --insecure-storage` as the engineer who owns the install, which keeps the token in `gh`'s hosts file instead (in plain text, which is its cost). On macOS `codeo serve check` reads `gh`'s `hosts.yml` (it never calls `gh`, and ignores `GH_TOKEN`, which `sshd` does not have) and fails with `gh token: not in gh's hosts file (<path>), so a session under sshd cannot read it; run gh auth login --insecure-storage` when the token is only in the keychain.
7. Run `codeo serve check`. It prints whether the line, `serve.conf` and the volume are present, and whether the home container mounts the volume (`home container <name>: mounts <volume>`, or `does not mount <volume>; run codeo home --rebuild`, or `not found`), and exits 1 when a part is missing or the home container lacks the mount. It needs `gh` signed in on the host to answer (without it, `check` stops with `cannot tell who you are`). It also compares the login `serve.conf` recorded with the one `gh` answers, and exits 1 naming both when they differ or when none is recorded (`serve.conf login: records <login> but gh says <login>; run codeo serve install`; on a worker that message reads `run codeo serve uninstall here, then codeo serve remove <name> and codeo serve add on the controller`, and `no login recorded` reads `run codeo serve remove <name>, then codeo serve add, on the controller`; on an unnamed worker both read `run codeo serve uninstall here, then codeo serve install`). It prints `role: controller`, `role: worker (<name>)` or `role: unconfigured` on the line after `platform:`; a worker is not asked for the volume or a home container, and a controller whose `authorized_keys` holds a second `codeo-serve` line fails, and `check` says how many other lines there are and that the line is to be deleted by hand. On a host with a `serve.conf` (a worker too) it prints `docker: answers` or a `docker:` line that says what failed, because it runs `docker info` under the `PATH`, `DOCKER_HOST` and `DOCKER_CONFIG` that file records. On macOS, for a controller and a worker, it then prints `docker buildx: found`, `docker config: has auths, so Docker does not ask the keychain` and `gh token: stored in gh's hosts file`. Each of the `docker:`, `docker buildx:`, `docker config:` and `gh token:` failures exits 1: `docker config:` fails when `serve.conf` records no `docker_config`, when the file is missing, or when it has no `"auths"`, and a recorded `docker_config` that `serve.conf` cannot hold is reported once, as `docker: serve.conf has a bad docker_config; <fix>`; the fix is `run codeo serve install` (on a worker, `run codeo serve uninstall here, then codeo serve remove <name> and codeo serve add on the controller`). It reports whether the service is installed; it does not contact `sshd`, so use `home-launch.sh ping` from the home container to see that the service answers.
8. In a project that already has `.codeo/overlays/init.md`, bring its host-workflow paragraph up to date: the file is a seed, so codeo never rewrites it and `/codeo:init` keeps printing the manual commands until it holds the "Try the host service first" paragraph. Delete the file and run `bash <plugin>/scripts/containers.sh` (it writes the absent file from the template; keep a copy of edits of your own), or copy that paragraph from `templates/containers/.codeo/overlays/init.md` by hand.

**Per platform.**

- **Linux** needs nothing beyond the list above.
- **macOS.** Turn on Remote Login (System Settings > General > Sharing), so that `sshd` runs. `codeo serve install` records the `PATH` that finds `docker`, `git` and `gh` (a session under `sshd` has a minimal one), the active Docker context's endpoint, and a Docker config with no credential helper and a placeholder `auths` entry: a pull or build of a public image under `sshd` then does not need the locked keychain (see *The keychain over SSH on macOS*). That config lists the existing Docker CLI plugin directories (`cliPluginsExtraDirs`), so buildx and compose stay available to the service. `codeo serve check` runs `docker info` and `docker buildx version` under the `PATH`, `DOCKER_HOST` and `DOCKER_CONFIG` that `serve.conf` records and prints `docker: answers` and `docker buildx: found`; the `docker:` line is printed on every platform and for workers, and only `docker buildx:`, `docker config:` and `gh token:` are macOS-only; on macOS it also prints `docker config: has auths, so Docker does not ask the keychain` when the recorded Docker config holds `"auths"` (it fails with a `docker config:` line when `serve.conf` records none, the file is missing or it has no `"auths"`, and with one `docker: serve.conf has a bad docker_config; <fix>` line when the recorded value cannot be kept; `check` never writes it), and `gh token: stored in gh's hosts file` when `gh`'s `hosts.yml` holds a token, and fails with the matching line for each that is missing. The engine is Docker Desktop, OrbStack or Colima. An image from a private registry still needs the keychain unlocked. The service runs under macOS's `/bin/bash` 3.2 and BSD tools. `bash tests/serve-live.sh` has run on a real Mac (Docker Desktop), and a start requested through the pool from a Linux home container has run an issue's container there. The rotation check of `tests/serve-live.sh` (a second start moving on to the next host) and a start requested from a home container on the Mac itself are not verified.
- **WSL2.** The engine is installed inside the distribution, and `sshd` runs in it. Another machine reaches the distribution by mirrored networking, or by a port proxy from Windows to the distribution's address (`CODEO_SERVE_PORT` and `codeo serve add <name> <user>@<address>:<port>` name a port other than 22). Docker Desktop's WSL integration is not supported: a container started through it runs on Windows, not in the distribution, and `codeo serve install` and `codeo serve authorize` (run by `add`) print a warning when they detect it. WSL1 is not supported: `install` refuses it and `add` refuses a WSL1 host before enrolling it. `bash tests/serve-live.sh` has run in a WSL2 distribution with the engine and `sshd` installed in it, and a container there reached `sshd` through `host.docker.internal`. A real start of an issue's container, and a pool rotation that ends on WSL2, are not verified there.

**The protocol.** `home-launch.sh` sends one request and the host answers with `serve:` lines.

| Request | Answer | Meaning |
|---|---|---|
| `start <N> <branch>` | `serve: started codeo-<owner>-<N>` | The container is running and its lock is taken. |
| `status <N>` | a `serve:` line | Reports the container `codeo-<owner>-<N>`; read-only. |
| `ping` | `serve: ok` | The service is reachable. |

A refused request prints `serve: refused: <reason>` and exits 2; a valid one that could not be served prints `serve: failed: <reason>` and exits 1. `home-launch.sh` exits 0 when the container started, 1 when the request was refused or failed (the reason is printed), and 3 when there is no service to ask.

**What is refused.** The request is split on spaces and must be exactly one of the three forms above. The script refuses, and runs no `docker` or `git` command, for:

- a number that is not a positive integer without a leading zero;
- a branch name that does not start with a letter or digit, holds anything but `A-Z a-z 0-9 . _ / -` or contains `..`;
- extra words, an unknown word, an empty request or a control character.

It also refuses `start` for a branch that is not on origin (`serve: refused: branch is not on origin`) or does not hold `.codeo/<N>/init.md` there. Only a missing branch is a refusal: when origin cannot be reached or the fetch fails (no network, a bad credential, a git call that runs over 60 seconds), the answer is `serve: failed: could not reach origin` and the last line git printed, exit 1, so a retry makes sense. An existing container `codeo-<owner>-<N>` is answered once per setup. On a home machine without a pool the service answers `serve: failed: <reason>` (exit 1), because `codeo-container.sh` stops with "already exists". With a pool the client asks every host first and refuses before any start is sent: `home-launch: refused: #<N> is already on <name> (<container> <state>)` (exit 1; see *Rotation*). Either way, remove the old container with `codeo rm <N>` first. A caller without the key is refused by `sshd` before the script runs.

**One start per issue.** A start holds the lock directory `.start-<N>.lock` in the serve directory for its whole run, with its process id in it. A second `start` for the same issue while the first runs fails at once with `serve: failed: a start for #<N> is already running`, and races nothing; a lock whose process is gone (or that holds no process id after a short wait) is taken over. `status <N>` answers `running lock taken` only when the container's `.codeo/active` names issue `<N>`; a running container whose lock names another issue, or none, answers `running lock not taken`.

**A start outlives a lost client.** The container script writes to a log on the host, not to the connection, and the service ignores a hang-up, so a cut-off `ssh` call (a tool call that timed out) does not stop the start. Run `bash .devcontainer/scripts/home-launch.sh status <N>` afterwards: `running lock taken` means it started. Soon after a timeout, `missing` or `running lock not taken` can mean the start is still in progress; check again before starting by hand.

**The fallback.** With no service (not installed, `sshd` unreachable, a home container without the volume), `home-launch.sh` exits 3 and `/codeo:init` prints the manual commands, `codeo issue <N> <branch>` and the rest, to run in a host shell. A refusal or a failure (exit 1) prints its reason and then the same commands.

**Attach to the new container.** In VS Code on the host, run *Dev Containers: Attach to Running Container…*, choose `codeo-<owner>-<N>` and open the folder `/workspaces/codeo-<N>`. When the host is another machine, connect to it with Remote-SSH first, then attach. A new container starts signed out: run `claude auth login` once in its terminal, then `/codeo:plan`.

**Why the home container still has no engine.** The home container holds no container engine and no Docker socket. The key it holds can run only `codeo-serve.sh request` (`restrict` turns off forwarding, a terminal and every other command), and that script accepts the three requests above and runs only `codeo-container.sh issue <N> <branch>`, a read-only `docker inspect` and `docker exec ... test`, and, for the branch check of a `start`, `git ls-remote` on the repository `serve.conf` names and `git init --bare` with a `git fetch` (depth 1, no blobs) into a throwaway temporary repository, which it removes afterwards.

**If the key is stolen.** The key can send `ping`, `status <N>`, and `start <N> <branch>` for any number whose branch on origin holds `.codeo/<N>/init.md`. The host builds that branch's Dockerfile, so who can write to the repository bounds what a thief can run, and the service applies no rate limit. The `--add-host host.docker.internal:host-gateway` entry also lets the home container reach any service the host has bound to the Docker bridge, not only `sshd`. The key line carries no source-address restriction, so a copied key works from any machine that can reach the host's `sshd`; restrict it with a firewall or `sshd`'s own `Match Address`. With a pool of hosts the same key is on every host; see *A pool of hosts* for revoking it.

**When `docker` is not found.** Under `sshd` the `PATH` is minimal, so a `docker` in `/usr/local/bin` or a rootless Docker may not resolve; run `codeo serve install` as the engineer who owns the Docker setup and check that `ssh` to the host finds `docker`. A duplicate-container confirmation by the tracker cannot be answered over the request, so the start then fails cleanly and `/codeo:init` falls back to the manual commands. The start also runs the tracker's confirm step, which needs `gh` authentication under `sshd`: a `GH_TOKEN` exported only from a shell profile, or a locked keyring, makes every start fail with `serve: failed: track: …`, and init then falls back to the manual commands. Run `gh auth login --insecure-storage` as the engineer who owns the install: the token then goes into `gh`'s hosts file, which `sshd` sessions read, whereas the default store, a keyring, is not available to an `sshd` session (the cost is a token kept in plain text in that file).

## A pool of hosts

One host is enough; a pool is more hosts that start issue containers too. With a pool, `/codeo:init` run in the home container starts each new issue's container on the next healthy host in turn, and `codeo shell`, `codeo rm` and `codeo done` run on the host that holds the container. The hosts are Linux, macOS or WSL2 in any mix. Only the start rotates: `codeo go` starts the container the way `/codeo:init` does, and prints the host it landed on, while `codeo issue` and `codeo list` typed on a host stay on that host (`codeo issue` says so with a note, and refuses when a pool host already holds the container).

**Roles.** A host has one of three roles, read from its `serve.conf`: `unconfigured` before `codeo serve install` or `codeo serve authorize` has run, `controller` after `install`, and `worker` after `authorize` (run by `codeo serve add` on the host). `install` writes `role=controller` (with `kind=installed`) and `authorize` writes `role=worker`; a `serve.conf` written without a role is read by what it holds (`kind=installed`, a `serve.known_hosts` file or `name=local` is a controller, any other `name=` a worker), and nothing rewrites it. On a host whose `serve.conf` is gone, `install`, `authorize`, `deauthorize`, `uninstall` and `check` read the role by its `authorized_keys` line (a codeo-serve line with a `serve.known_hosts` file is a controller, one without is a worker, and no line is `unconfigured`), while `add`, `remove`, `hosts`, `home`, `go` and `done` read it as `unconfigured`. The rule is that a pool has one controller; every other host is a worker, and `add`, `remove`, `hosts`, `home`, `go` and `done` run only on the controller. The state diagram shows which command moves a host between roles; a command that would break the pool is refused, with exit 1 and nothing written.

```mermaid
stateDiagram-v2
    [*] --> unconfigured
    unconfigured --> controller: serve install
    controller --> unconfigured: serve uninstall
    unconfigured --> worker: serve authorize (run by serve add)
    worker --> unconfigured: serve remove / deauthorize of its last key / serve uninstall
    controller --> controller: serve install (no change)
    worker --> worker: serve authorize, same key and name (no change)
```

| Role | It owns | Commands that run on it |
|---|---|---|
| `unconfigured` | Nothing of the pool: no `serve.conf`. | `serve install` (becomes the controller), `serve authorize` (becomes a worker, run by `add`), `serve check`, `serve hosts`, and every `codeo` command that does not need a pool. `serve add` and `serve remove` are refused: `this host is not a controller: run codeo serve install here first`. |
| `controller` | The key pair, the `<codename>-serve-<owner>` volume, `pool.conf` and the host keys of the workers. | Everything: `serve add`, `remove`, `hosts`, `check`, `uninstall`, and `codeo home`, `go` and `done`. `serve authorize` and `deauthorize` are refused. |
| `worker` | One `authorized_keys` line (the controller's key, forced to `codeo-serve.sh request`), a `serve.conf` with the name and login `add` sent, and the containers the controller starts on it. | The three requests of the key, `serve check`, `serve deauthorize`, `serve uninstall`, `codeo issue`, `shell`, `rm`, `list` and `open`. `serve add`, `remove` and `hosts` are refused with `this host is a worker (<name>): run codeo serve <verb> on the controller`, and `codeo home`, `go` and `done` with `<command>: this host is a worker (<name>); run codeo <command> on the controller`. |

**`pool.conf`.** The pool is the file `pool.conf` in the home machine's serve directory (`~/codeo`, or `CODEO_SERVE_HOME`), one line per host: `<name> <user> <address> <port>`. Blank lines and lines starting with `#` are ignored. `<name>` is a lowercase letter, then lowercase letters, digits and `-`, at most 24 characters, and `local` is reserved for the home machine. `<user>` starts with a letter or `_` and holds letters, digits, `.`, `_` and `-`; `<address>` is a host name or IP address that does not start with `-`; `<port>` is 1 to 65535. Every field is checked when the file is read, by `codeo-pool.sh` on the host and again by `home-launch.sh` in the home container, and a bad line stops the command with one message (exit 1) instead of being skipped. The file is read line by line and never sourced. `codeo serve add` and `remove` keep it and write it, with the pool's `known_hosts`, to the volume `codeo-serve-<owner>`, which the home container mounts read-only. `codeo serve install` records `kind=installed` in `serve.conf` and has the sync write the pool to the volume. The `local` line (this machine's own service, `host.docker.internal`) is written only beside another host, so a machine that installed the service and has no other host has no `pool.conf` on the volume and is answered through its `client.conf`, as the single host. After the first `codeo serve add`, `pool.conf` holds `local` and the added host, and `status` and `ping` print `local: serve: …` too; `codeo serve remove` of the last other host takes `pool.conf` off the volume again. An install made before `kind=` was recorded keeps its `local` line when `serve.known_hosts` exists.

**Commands**, run on the home machine:

| Command | What it does |
|---|---|
| `codeo serve add <name> <user>@<address>[:<port>]` | Enrols a host (port 22 when none is given). A name already in the pool, or an address and port already in it under another name (the address compared without regard to case), is refused. Controller only: a worker refuses it, and an unconfigured host says to run `codeo serve install` first. |
| `codeo serve remove <name>` | Takes the key off the host (`deauthorize` also makes the host forget the name `add` gave it) and drops the host and its host key from the pool. A host that does not answer is a warning with the line to run there. Controller only, as `add`. |
| `codeo serve hosts` | Lists `<name> <user>@<address>:<port>` per host, `local` first when this machine has the service installed. Controller only: a worker refuses it, and an unconfigured host answers as it does without a pool. |

**What `add` needs.**

- Your own SSH login from the home machine to the host, without a prompt (`BatchMode`): `ssh <user>@<address>` must already work with a key or the agent. The restricted key never logs in; `add` uses your login.
- `codeo` installed on the host, and `codeo update` run there: `add` runs `codeo serve authorize` on the host, a verb that a `codeo` from before the pool does not have. The host also needs its own `sshd` and a container engine (Docker Desktop, OrbStack or Colima on a Mac; an engine inside the distribution on WSL2). `codeo serve install` is not needed there: `add` sends your GitHub login; `authorize` records it when the host has none and refuses when the host records another. A host whose `serve.conf` records another login refuses with `serve: this host records the login <recorded> but the key belongs to <sent>: run codeo serve uninstall here first` and writes nothing; the way out is `codeo serve uninstall` on that host, then `codeo serve remove <name>` and `codeo serve add` on the controller.
- `gh` signed in on the host as the same GitHub login, and readable by `sshd` sessions (`gh auth login --insecure-storage`, see *When `docker` is not found*): every start on the host runs the tracker's `confirm` step, and every `codeo shell` and `codeo rm` there asks `gh` for the login, so a host where `gh` cannot read starts no containers.
- The key made once on the home machine, by `codeo serve install` there (the same key as for the single host). `add` authorizes its public half on each host with the same restricted line, whose forced command is `codeo-serve.sh request`, so a pool host accepts the same three requests and nothing else.
- On the host, `ssh <user>@<address> "bash -lc 'command -v codeo'"` must print a path: `add` and the commands that follow run `codeo` in a login shell (`bash -lc`), which reads `~/.profile` or `~/.bash_profile` and not `~/.zshrc` or `~/.bashrc`, so put `~/.local/bin` on `PATH` in one of the first two on that host, a Mac included. Without it `add` fails and `codeo` is `command not found` there.
- On the home machine, the home image, made by `codeo home --rebuild`: `add` runs docker to derive the key's public half from the volume.
- The host key, which `add` reads from the host over your own session and saves in the pool's `known_hosts`. The home container then checks it strictly (`StrictHostKeyChecking=yes`) and never takes a host key on first use.

When the write to the volume fails, `add` puts `pool.conf` and `known_hosts` back as they were and prints the line that removes the key from the host.

```mermaid
sequenceDiagram
    participant I as /codeo:init (home container)
    participant L as home-launch.sh
    participant A as host a
    participant B as host b
    participant C as host c
    I->>L: start N branch
    loop status N on each host in turn (connect limit 5 s per host)
        L->>A: ssh status N
        A-->>L: serve: codeo-owner-N missing
        L->>B: ssh status N
        B--xL: no answer
        L->>C: ssh status N
        C-->>L: serve: codeo-owner-N missing
    end
    L->>L: any host holds N? no. Next after the cursor: c
    L-->>I: home-launch: skipped b: did not answer (stderr)
    L->>C: ssh start N branch
    C-->>L: serve: started codeo-owner-N
    L-->>I: exit 0, "home-launch: started on c", skipped b reported
```

**Rotation.**

- `start` first sends `status <N>` to every host, as the health check, one host after another (hosts tried in turn). The five seconds is a connect limit per host, so each host that is down adds up to five seconds before the start. A host that does not answer is down for this request. Each `status` and `ping` call is also bounded: one that has not finished within `CODEO_POOL_TIMEOUT` seconds (a positive number; default 20, and 0 or anything else is 20) is abandoned and the host counts as up with its docker not answering, `home-launch: skipped <name>: docker did not answer`, so a host whose docker hangs cannot hold the start. The holder lookups of `codeo shell`, `rm` and `done` use the same limit for each host. A host that answers `status` with something that is neither a container state nor a refusal ends the request: `home-launch: <name> gave an answer that is not a container state`, exit 1.
- The cursor is the file `/workspaces/.codeo-pool` (`CODEO_POOL_STATE`) in the home container, which holds the name of the host used last. The start goes to the first host that answered after it, in the order of `pool.conf`, wrapping around. The name is written before the start runs, so a host whose start fails is not chosen again by the next start (the failed request is not retried on another host). A host whose docker does not answer (`docker unavailable`, or no answer within `CODEO_POOL_TIMEOUT`) is skipped like a host that does not answer: `home-launch: skipped <name>: docker did not answer`. A host that refuses (`serve: refused…`: an older service, or a key it does not accept) is skipped too, `home-launch: skipped <name>: refused`, and does not end the request. A missing or unreadable file, or a name no longer in the pool, starts from the first host; a write that fails is a warning.
- Each host that did not answer is reported on stderr as `home-launch: skipped <name>: did not answer`, before the start is sent, and `/codeo:init` shows these lines. `bash .devcontainer/scripts/home-launch.sh ping` shows which hosts answer: `<name>: serve: ok` for each that does, `<name>: did not answer` for each that does not, and exit 0 when any answered. `status <N>` asks every host the same way.
- A start that fails on the chosen host is not tried on another one. The reason is printed and `/codeo:init` prints the manual commands.
- A host that already has the issue's container, running or stopped, refuses the whole request: `home-launch: refused: #<N> is already on <name> (<container> <state>)`, exit 1. Nothing is started on a host that answers and has it, so the check covers the hosts that answer; a holder that is down or whose docker does not answer is skipped, and the tracker's confirmation is the second line against a duplicate. Attach to that container, or remove it with `codeo rm <N>`. On a home machine without a pool the service answers instead (`serve: failed: …`, see *What is refused*).
- When no host could take the start (each was down, up with its docker not answering, or up and refusing), `home-launch: no host answered` and exit 3 after a `skipped <name>` line for each: `/codeo:init` prints the manual commands, as for a single host with no service.

**`codeo shell`, `rm` and `done` find the holder.** On the home machine, each of these first finds the host that holds the container, then runs `codeo shell <N> --container` or `codeo rm <N> --container` there over your own SSH login (`ssh -t` for `shell`, `--force` passed on for `rm` only when you gave it), and exits with that command's status. `done` makes its proofs on the home machine, runs the removal on the holder (never with `--force`) and records it on the home machine. `--sandbox` never asks: sandboxes stay local.

```mermaid
flowchart TD
    S["codeo shell/rm/done N (home machine)"] --> P{pool.conf present?}
    P -- no --> L0["this machine's docker, as without a pool"]
    P -- yes --> K{kind flag?}
    K -- "--sandbox" --> SB["the local sandbox; no host is asked"]
    K -- "none or --container" --> D{container on this machine's docker?}
    D -- yes --> L0
    D -- no --> T{"tracking comment names a pool host that confirms?"}
    T -- yes --> R["ssh -t user@host codeo shell/rm N --container"]
    T -- no --> Q["ask every other host: codeo serve holds N, each bounded"]
    Q -- exactly one --> X{"local sandbox of N too, and no kind flag?"}
    X -- yes --> E4["stop: both exist, add --container or --sandbox"]
    X -- no --> R
    Q -- several --> E2["stop: several hosts hold N, named"]
    Q -- "none, a host did not answer" --> E3["stop: no pool host holds N; --sandbox acts on a local sandbox"]
    Q -- "none, every host answered" --> F{"--force with --container, or a local sandbox only?"}
    F -- "--force --container" --> L0
    F -- "sandbox only, no flag" --> SB
    F -- otherwise --> E1["stop: no pool host holds N"]
```

A tracked `local` names no particular machine, so the holder lookup asks every host (this machine's own Docker was checked first). The tracking comment is a hint that saves asking every host, never the proof: the host it names is asked to confirm with `holds`, which reads only that host's own Docker, and a host that confirms ends the lookup without asking the others. A host that does not answer the question, or whose docker does not answer it within `CODEO_POOL_TIMEOUT` seconds, is reported as `codeo: skipped <name>: did not answer` or `codeo: skipped <name>: docker did not answer`, and a tracked host that did not answer is asked once, not again in the sweep. When no host holds the container and one of them did not answer, the command stops with `no pool host holds #<N> (it may be on a host that did not answer: <names>); codeo shell|rm|done <N> --sandbox acts on a local sandbox` (exit 5), also with `--force` and `--container`, because the host that did not answer may hold it. When every host answered and none holds it, `codeo rm <N> --force` and `codeo shell <N> --container` print the lookup's message and go on with this machine's own Docker, so `codeo rm <N> --force --container` removes a leftover volume or image here. `codeo rm <N> --force` alone goes on locally too, but with no kind flag the local path needs a container or a sandbox to name the kind, so with neither it ends `no container codeo-<owner>-<N> or sandbox codeo-<N> found`; and with no flag and a local sandbox of the issue, when no pool host holds the container, the sandbox is acted on. A remote holder together with a local sandbox of the same issue, and no `--container` or `--sandbox`, is refused (`both a container (on <host>) and a sandbox (codeo-<N>) exist; add --container or --sandbox to pick one`). Several holders stop the command, with or without a flag. When no host holds it, every host answered and this machine's own Docker did not answer, the command prints `pool: this machine's docker did not answer`, naming Docker rather than a missing host, and stops; with `--force` or `--container` it prints that message and goes on with this machine's own Docker.

**Which container a host reports.** `status`, `holds` and the local check all use one rule: the first container of the issue that is the caller's, in this order: `codeo-<owner>-<N>` for the recorded login, then the legacy `codeo-<N>`, which counts only when its `codeo.owner` label is the caller's. A legacy container labelled for someone else, or with no label, is not held.

**`rm` and `shell` on a host use that host's docker settings.** The remote command runs under `bash -lc`, which has no `PATH`, `DOCKER_HOST` or `DOCKER_CONFIG` from the service's configuration, so `codeo` first reads them from the host with `codeo serve env` (the `path`, `docker_host` and `docker_config` of its `serve.conf`; it prints nothing the forced key could ask for) and exports them in front of the remote `codeo rm` or `codeo shell`. A host with an older `codeo` that has no `serve env` is run without them; a value outside `A-Za-z0-9._/+:-` stops the command with `pool: the host's docker setting is not valid`.

**Other things to know.**

- `codeo serve install` on a worker is refused, exit 1 and nothing written: `this host is a worker (<name>) of another controller's pool: run codeo serve remove <name> on that controller, or codeo serve uninstall here, before codeo serve install`. On a controller, `install` keeps its key and prints `serve: already installed`, but it rewrites `serve.conf` (with `role=controller`, `kind=installed` and `name=local`) and `serve.known_hosts`, and writes the pool to the volume again. A host that reads `worker (unnamed)` (a key line and no name in `serve.conf`) is completed by `install` when the volume holds the key, and otherwise refused with `run codeo serve uninstall here, then codeo serve install`; `uninstall` cleans it. A machine with `serve.conf` but no `serve.known_hosts` (an install made before the pool): until `codeo serve install` is run once on that machine (it records the host key), `codeo serve add`, `remove` and the pool sync refuse with one line naming it, because the volume would lose the key every request to `local` needs.
- A machine is the controller or a worker, never both. `codeo serve authorize` on a controller is refused: `this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first`. On a worker, `authorize` accepts only the key it already has, under the name it already has; another key is refused with `this host is already a worker for another controller's key: run codeo serve remove <name> on that controller, or codeo serve uninstall here, first`, and the same key under another name with `this host is already in the pool as <name>: run codeo serve remove <name> on the controller first`. The name `local` is reserved for the controller: `bad name: local is reserved for the controller`. `codeo serve deauthorize` on a controller is refused too (`this host is the controller: deauthorize is for workers; run codeo serve uninstall to remove the service here`). A refusal writes nothing and asks neither `gh` nor Docker. A reinstall that makes a new key leaves every pool host authorizing the old one: run `codeo serve remove` and `codeo serve add` for each host again.
- A controller whose `authorized_keys` holds a second `codeo-serve` line of its serve home (another controller's key, left by an older `authorize`) fails `codeo serve check`, which says how many other lines there are and that the line is to be deleted by hand; nothing removes it.
- `codeo serve uninstall` removes the `authorized_keys` lines codeo wrote for this script (the pool key's among them), `serve.conf` and the volume. When a container still uses the volume it is emptied instead: the private key, `known_hosts` and `client.conf` go, and the copy of `pool.conf` stays on it. `~/codeo/pool.conf` on the machine stays too, so a later `install` and `codeo serve add` find the pool as it was; take a host out with `codeo serve remove` first when it should leave the pool.
- On a worker with a name, `codeo serve uninstall` needs neither `gh` nor Docker; on an unnamed worker it also clears the volume when `gh` and Docker answer, and exits 0 without them. It removes the `authorized_keys` lines, `serve.conf` and `docker-config`, which returns the host to `unconfigured`, and, for a worker with a name, prints `serve: this host was the worker <name>: if its controller is reachable, run codeo serve remove <name> there`, so the controller drops the host from its pool (an unnamed worker prints only `serve: uninstalled`). `codeo serve deauthorize` of the worker's last key does the same teardown of `serve.conf` and `docker-config`; `codeo serve remove` on the controller reaches it through `deauthorize`.

**If the key is stolen.** The pool uses one key, and `add` installed its public half on every host. A thief with it can send `ping`, `status <N>` and `start <N> <branch>` to every host in the pool, for any number whose branch on origin holds `.codeo/<N>/init.md`; what *If the key is stolen* above says for one host holds for each of them, the lack of a source-address restriction included. To revoke it, run `codeo serve remove <name>` for every host (each takes the key line off its host over your login; a host that does not answer prints the line to run there), then `codeo serve uninstall` and `codeo serve install` on the home machine for a new key, then `codeo serve add` for every host again. Until each host has dropped the old line, the old key still starts containers on it.

## The host record

A container cannot see the machine it runs on, so `codeo-host.sh` reads the host's facts and the launcher writes them into the container as `~/.codeo-host`. The file is in the container's home directory, outside the clone and the `/workspaces` volume, so it is never committed or pushed. It is plain `key=value` lines under one `#` comment line: `captured` (UTC time), `source` (`host-command`, `sandbox` or `dev-container`), `after_creation` (`yes`, present only on a late record), `container`, `image`, `host_name`, `pool_role` (`controller`, `worker` or `none`), `pool_name` (the serve name; `unnamed` when a role has no name, `none` with no pool), `host_user`, `host_os` (name and version; under WSL `(WSL1, <distro>)` or `(WSL2, <distro>)`), `host_arch`, `host_cpus`, `host_memory` (rounded to the nearest GiB; under WSL2 the VM's, read `(WSL2 VM, <distro>)` after the value, and under WSL1 the Windows machine's, with no caveat), `engine` (the Docker version, or `sbx <version>` for a sandbox), `lan_ip` (the private address of the interface the default route uses; IPv4 10/8, 172.16/12, 192.168/16, 100.64/10 and 169.254/16 count, and so do IPv6 fc00::/7 and fe80::/10 when a probe returns one (`hostname -I` can list them; `ip -o -4` and `ipconfig` give IPv4); a public address reads `unknown: the host's address is public, so it is not recorded` (a value whose first octet is 0, 127 (loopback) or 224-255 (multicast, reserved), an IPv6 `::`, `::1` or `ff…` value, or a malformed one is not an address, so it reads `unknown: <tool> printed nothing usable`); under WSL2 the address and the memory are read inside the WSL VM, not on the Windows machine, and each reads `(WSL2 VM, <distro>)` after the value (the address reads `(WSL2 VM, <distro>)` unless `wslinfo --networking-mode` prints `mirrored`, where the address is the Windows machine's and reads plain; the memory caveat holds in both modes), while under WSL1 they are the Windows machine's and read plain; behind a VPN whose tunnel is the default route, the tunnel's address is recorded, and on Linux with `ip`, when the default route's interface name starts `tailscale`, `wg`, `tun`, `tap`, `utun` or `zt`, it reads `(on <iface>, a tunnel interface)`) and `wifi` (which reads `none` on a Linux host that has network interfaces but no wireless one and is not WSL; on WSL it is never `none`, because the interfaces are the VM's and say nothing about the host's Wi-Fi: it is the network name when `iwgetid` or `nmcli` reports one, else an `unknown:` value). On Linux the default route's `ip route get` source decides the address, and without a usable route source the global addresses of `ip -o -4 addr` count, skipping `docker*`, `br-*`, `virbr*`, `veth*` and the tunnel interfaces (names starting `tailscale`, `wg`, `tun`, `tap`, `utun` or `zt`), or, without `ip`, `hostname -I` skipping 172.17.*, where a pick in 172.16/12 reads `(from hostname -I, interface not known)`; on macOS it is the address of the interface `route -n get default` names, else `en0`, then `en1`, which reads `(on en0, the default route was not read)` (or `en1`). A fact the host cannot supply reads `unknown: <reason>`, never an empty value, and a command that exits non-zero with output reads `unknown: <cmd> failed`. `wifi` is recorded only on positive evidence: on macOS it comes from the Mac's Wi-Fi device (found with `networksetup -listallhardwareports`) and only from a `Current Wi-Fi Network: ` line, so it reads `unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)`, `unknown: this Mac has no Wi-Fi interface` when the port list has none, or `unknown: networksetup gave no usable Wi-Fi device name` when a Wi-Fi port gives no readable device; on Linux `iwgetid` then `nmcli` give it, and when both are silent it reads `unknown: neither iwgetid nor nmcli reported a network` when both are installed, and `unknown: nmcli reported no active Wi-Fi network` only when `iwgetid` is not installed and `nmcli` lists networks but none is active. `engine` reads `Docker Engine <version>` when Docker reports no platform name. `codeo-host.sh` reads local commands and files only. It calls no network service, so the public IP is never read.

The record is written once, when the container is created, and never refreshed. `codeo home` and `codeo shell home|<N>` (`codeo-container.sh home` and `shell`) write one late into a container that has none, such as one created without a record, and mark it `after_creation=yes`: the facts are the host's at that time, not at creation, and the image is read from the container with `docker inspect` (else `unknown: the image was not read from the container`). `codeo issue <N>` stops at an existing container unless `--rebuild` is given, so it writes none. For a sandbox only `codeo issue --sandbox` does so; `shell` and `open` of a sandbox write nothing. `--rebuild` creates the container again, so it gets a normal record, not a late one. When `codeo-host.sh` is not beside the script, or the capture or the write fails, the launcher prints one `note:` line and goes on: a failed record never fails a creation. `CODEO_HOST` names another `codeo-host.sh`.

```mermaid
sequenceDiagram
    actor Engineer
    participant Launcher as codeo-container.sh
    participant Docker as Docker on the host
    participant Host as codeo-host.sh
    participant Container as container (~/.codeo-host)

    Engineer->>Launcher: codeo home / issue N / shell
    Launcher->>Docker: create the container, or find the running one
    Launcher->>Container: is ~/.codeo-host there (a VS Code placeholder counts as absent)?
    alt a launcher's record exists
        Container-->>Launcher: yes, leave it as it is
    else none, or a VS Code placeholder
        Launcher->>Host: capture --name --image --source host-command [--late]
        Host-->>Launcher: the record on stdout
        Launcher->>Container: write ~/.codeo-host (mode 600)
    end
    Engineer->>Container: /codeo:meta
    Container-->>Engineer: the record, as a snapshot
```

`--late` is added when the container already existed, and `/codeo:meta` then shows the heading `Host record, written after this container was created` and a `Recorded by` row where a record written at creation shows a `Created by` row. A container VS Code starts is not made by a launcher, so nothing of codeo's runs on the host: the start script writes its record instead, only when a launcher did not start the container (`CODEO_CMD_MODE` unset), the sandbox marker `~/.codeo-sandbox` is absent and no record is there, with the capture time, `source=dev-container`, `container=unknown: not known inside the container (clone folder <name>)` and each host fact `unknown: VS Code started this container, and nothing of codeo's ran on the host`. A launcher keeps any record whose `source=` is not `dev-container`, so a launcher's record is never rewritten, and replaces a `source=dev-container` placeholder with the real record, late. A launcher sets `CODEO_CMD_MODE`, VS Code never does, so a container a launcher started that has no record gets none from the start script: the real one comes late from `codeo home` or `codeo shell` (container) or `codeo issue <N> --sandbox` (sandbox). `/codeo:meta` works in the home container, an issue container and a sandbox, with no lock needed. It also works in a host checkout, where it reads the same facts live with `capture --source host` and stores nothing; in a container or sandbox its live table (`This container, now` or `This sandbox, now`) follows the snapshot. Its table has a `Likely stale` column, and ⚠️ in that column marks the engine, the LAN IP, the Wi-Fi name and the host OS version (the `Engine`, `LAN IP`, `Wi-Fi` and `Host OS` rows). The line under the table says the record is a snapshot taken at creation (a late record: "taken when the record was written, after the container was created") and that ⚠️ marks the facts most likely to have changed since. `.sbx/README.md` describes the sandbox side.

## What the start script does

`.devcontainer/scripts/devcontainer-start.sh` runs when the container is created.

- On `main` (the base branch) it takes no lock. On an issue's branch it takes the workflow lock with codeo's `lock.sh`, from the `init.md` on that branch, and prints `lock: took the lock for #<N> on <branch>`.
- An empty `.codeo/active` holds no lock, so the script removes it, says so (`.codeo/active was empty and held no lock: removed it`) and goes on to take the lock on an issue branch.
- A `.codeo/active` that has content but names no issue holds no usable lock. A file names an issue when a line starts with `issue:` followed by a number (`issue:   87` or `issue: #87`); a file holding only a newline, or other text, does not. The script leaves such a file exactly as it is, takes no lock, and lists one TODO: `.codeo/active names no issue, so it holds no usable lock: look at it, remove it if it is not yours, then re-run this script`. This is the same on `main` and on an issue's branch. A file that names an issue is a held lock and is left alone.
- A `.codeo/active` that is empty but cannot be removed, or has content the script cannot read, is one TODO each (the second says the file may hold a lock) and takes no lock; a non-empty file it cannot read is never reported as naming no issue.
- When `core.fileMode` is false and the clone is on a Docker volume, the script restores the tracked files to the index's modes, turns `core.fileMode` on for this clone, and names the tracked files that are executable on disk but recorded `100644` and left as they are; when the `false` came from a wider scope than the clone's own config, it says which scope the clone's `true` overrides. When the `false` comes from a scope that outranks the clone's config (the `GIT_CONFIG_COUNT` or `GIT_CONFIG_PARAMETERS` variables, or a worktree config), the local `true` changes nothing, so it lists one TODO naming the scope instead and does not print `ready`. A mode listing that fails puts its reason in the TODO, and an interrupted run leaves no temporary `modes.*` file.
- It checks the clone folder against what the lock says. A folder that does not match is reported as a `todo:` line naming the folder to open the container with, and the container is left running.
- It runs `image-check.sh` and lists a TODO when the image was built from a Dockerfile other than the clone's, or records none to check; a rebuild fixes both. A matching image, an image VS Code built and a sandbox print nothing (see *What the image records*).
- It lists one TODO for each command in `.codeo/config.json`'s `tools` that `command -v` cannot find, naming the Dockerfile's Project toolchain section as the fix. An sbx sandbox is skipped, as is a missing or unusable config or list.
- It fills a `user.name` or `user.email` that the git config on the credentials volume lacks (`codeo-git-<owner>` for a container made from the command line, `codeo-git` for the VS Code route), each on its own, from the `~/.gitconfig` VS Code copies in from the host, else from `GIT_AUTHOR_NAME` / `GIT_AUTHOR_EMAIL`, and prints which key it set and from where (never the value). Only values written directly in ~/.gitconfig count: an identity kept in a file it [include]s or [includeIf]s is not followed, because VS Code copies only ~/.gitconfig into the container. It never changes a value already in the volume and copies nothing else from the host file. VS Code's copy can arrive after the script starts, so when a value is missing the script waits for the file to be there, not empty, and to stop growing (size and modification time unchanged over 0.2 seconds) for up to 10 seconds (`CODEO_GITCONFIG_WAIT`, where a value that is not a whole number counts as 10); a container whose volume already has the identity never waits. When no source has a value, it lists a TODO that names the sources it tried.
- It lists a TODO when agy, the optional second reviewer, is installed but not signed in (``agy (optional second reviewer) is installed but not signed in: run `agy` and sign in, or ignore this to review with Claude only``), or not verified as signed in when the sign-in could not be checked. Signing in is optional: sign in by running `agy` once in a terminal, or ignore the line and review with Claude alone.
- It records the clone folder, and only that folder, as trusted in Claude Code: it sets `projects["<clone>"].hasTrustDialogAccepted` to `true` in `$CLAUDE_CONFIG_DIR/.claude.json` (else `~/.claude.json`), so the "Trust this folder in Claude Code?" dialog does not appear and the folder's `.claude/settings.json` is in effect in the first session. It keeps every other key, and creates a missing file with mode 600. A file that is not valid JSON or not an object, or whose `projects` is not an object, is left alone and listed as a TODO. It runs on every create and rebuild because `~/.claude` is not on a volume.

## Roles and the guard

`.devcontainer/scripts/role.sh` says what role a checkout plays, from the clone folder (a container's Docker name), the workflow lock and the branch. It runs no container-engine command. A container is told from the host by `/.dockerenv` or `/run/.containerenv` (Podman). A clone on the host counts too: the home role also runs in a host clone named `<codename>-home` (see [The home checkout](../docs/home-checkout.md)).

| Role | Means | What the guard does |
|---|---|---|
| `home` | no lock, on the base branch, in the folder `<codename>-home`: a host clone, or the home container `codeo-home` | Lets `/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup` and `/codeo:wiki` (once the project has added its role-guard overlay for it) run. Refuses `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` in one line naming the role and where they run, an issue's checkout. |
| `issue:<N>` | locked for `<N>`; in a container also in the folder `codeo-<N>`, on the host in any folder | Lets `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` run. Refuses the home-only skills and names a home checkout. |
| `stale:<N>`, `stale:?` | no lock, and not home: `stale:<N>` in a container's folder `codeo-<N>`, `stale:?` in a `<codename>-home` (container or host clone) off the base branch | Refuses every guarded skill in one line that names the role and, from the clone's own dossier, what happened to the workflow: finished (the base branch, as this clone last saw it, carries the archived dossier; nothing more runs here, and `/codeo:cleanup` in the home container prints how to remove it), stashed (a stash not yet resumed; `/codeo:init #<N>` in the home container is the way back, never the start script, and this container is removed first), abandoned (an abandon not taken up again; nothing more runs here, and the container may hold the only copy of the work), a live dossier with no lock (a resumed stash and an archived dossier whose pull request is still open included; re-run `bash .devcontainer/scripts/devcontainer-start.sh` to take the lock), or nothing the dossier says. In a `codeo-home` clone off the base branch (`stale:?`) the refusal tells a home-only skill to switch back to the base branch, and sends any other skill to the container of the issue it is for. Otherwise a home-only skill is sent to a home checkout. |
| `mismatch:<N>:<folder>` | in a container, locked for `<N>`, in a folder other than `codeo-<N>` | Refuses every guarded skill. |
| `stray` | on the host, no lock, and a folder that is not `<codename>-home` | Refuses every guarded skill in one line: the checkout is neither the home clone nor an issue's; a home-only skill is sent to a home checkout, any other to an issue's. |
| `unguarded` | `CLAUDE_CODE_REMOTE=true`, or a container in a folder that is neither `<codename>-home` nor `<codename>-<digits>` | Lets everything run, as it does without a guard. |

A project that adopted the templates gets the same rule under its own codename: the clone `/codeo:setup --containers` ran in plays the home role on the host only in a folder named `<codename>-home` that holds no lock and is on the base branch; with no lock in a differently named folder it is `stray`, and off the base branch in `<codename>-home` it is `stale:?`.

A host checkout is never `unguarded`: it is `home`, `issue:<N>` or `stray`. A hosted web session is exempt, and so is a container in any other folder (a toolbox or distrobox container also has `/run/.containerenv`, so a clone there in a folder named `<codename>-home` or `<codename>-<digits>` is guarded). `/codeo:doctor`, `/codeo:meta` and `/codeo:setup` are outside the guard: `role.sh --check` exits 2 for them. `<codename>` is `.codeo/config.json`'s `codename`, else the clone's folder name.

Each guarded skill (`/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`, `/codeo:wiki` (its overlay is one the project adds), `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`) has a `role-guard` section in its overlay, `.codeo/overlays/<skill>.md`, that runs `bash .devcontainer/scripts/role.sh --check <skill>` as the skill's first step. `--check` exits 0 and prints nothing when the skill may run, and exits 1 with one line naming where the skill runs and this container's role when it may not; any other exit (the script is missing, or failed) is reported by the overlay text, which then goes on. A refusal ends the step; nothing the engineer says lifts it, and the way forward is the checkout the message names. `role.sh` with no arguments prints the role.

A container whose clone lacks the role script and the guard overlays, such as one created from a branch cut before the guard existed, is not guarded: it runs every skill as before until it is removed.

## Using this in another project

Everything above names codeo's own containers (`codeo-<owner>-home`, `codeo-<owner>-<N>`, `kbajpai/codeo`). Another project gets its own copy of these files, rendered from the plugin's `templates/containers/` with the project's names.

**Where the files come from.** `/codeo:setup --containers`, or `scripts/codeo-init.sh --env containers` from outside Claude Code, writes `.codeo/config.json` and then the container files into the project. [Adopting codeo with containers](../docs/setting-up.md#adopting-codeo-with-containers) describes both ways, and [docs/container-templates.md](../docs/container-templates.md) is the reference for the files, the names and the placeholders.

**Managed and seed files.** The scripts (`.devcontainer/codeo`, `codeo-container.sh`, `codeo-host.sh`, `codeo-track.sh`, `.sbx/codeo-sandbox.sh` and `.devcontainer/scripts/`) are managed: codeo rewrites them on request and checks them. The Dockerfile, `devcontainer.json`, `.sbx/claude-image` and the `.codeo/overlays/` files are seeds: written once, never overwritten, yours to edit. [docs/container-templates.md](../docs/container-templates.md#managed-and-seed-files) lists each.

**Checking and refreshing.** Run `bash <plugin>/scripts/containers.sh` from inside the project, where `<plugin>` is the installed plugin's directory. `bash .devcontainer/scripts/codeo-root.sh` run inside a project that has the container scripts prints it and exits 0, or exits 1 with one `codeo-root:` line when it finds no installed codeo (`CODEO_ROOT` overrides the lookup; one set to a directory without `scripts/lock.sh` fails). Otherwise it is the `installPath` recorded for `codeo@codeo` in the plugin registry, `~/.claude/plugins/installed_plugins.json` (an entry for another project is skipped; `CLAUDE_CONFIG_DIR` replaces `~/.claude`), a directory under `~/.claude/plugins/cache/` in a default install, and the command fails when that directory has no `scripts/lock.sh`. The command:

- With no flag, it writes each file that is absent and leaves a file that exists alone.
- `--check` writes nothing and classifies each managed file, exiting 1 when one is older than its template, edited or missing, and 0 when the only files that are not `ok` are `newer` (in codeo's own checkout a `newer` file is drift and exits 1). `/codeo:doctor` runs it.
- `--force` rewrites the managed files from the templates; the seeds stay. It refuses, exiting 1 and writing nothing, when a managed file is newer than its template, unless `--allow-downgrade` is given. `--check` and `--force` do not go together.

Each file gets one line, `containers: wrote <path>`, `containers: skip <path>` or `containers: <class> <path>` (with `--check`, the class is `ok`, `older`, `newer`, `edited` or `missing`). The status is 0 on success, 1 when `--check` finds a file that is older, edited or missing, when `--force` refuses over a newer file, or when the config is unusable, and 2 on a usage error.

**Your toolchain.** The shipped template's Dockerfile has no language runtime. Add your compilers and SDKs only between its two toolchain marker comments, so a later comparison with a newer template stays a small diff. This repository's own image adds `python3` there, as a tool for a session; no committed file requires it.

**Names.** With the config's `codename`, the project's containers are named:

| What | Name |
|---|---|
| Home container, its hostname and its volume | `<codename>-<owner>-home` |
| Issue container, its hostname and its volume | `<codename>-<owner>-<N>` |
| Clone folder of the home container, of an issue container | `<codename>-home`, `<codename>-<N>` |
| Credential volumes, one pair per owner | `<codename>-gh-<owner>` and `<codename>-git-<owner>` |
| Image of an issue container | `<codename>-dev:<codename>-<owner>-<N>` |

`<owner>` is the caller's GitHub login (`gh api user`; `CODEO_OWNER` is ignored); the names carry its slug (lowercase `[a-z0-9-]`, at most 24 characters) and the labels carry the raw value. A container is labelled `codeo.owner`, `codeo.repo` (`<owner>/<name>`, lowercase) and `codeo.kind` (`home` or `issue`); its `/workspaces` volume is labelled `codeo.owner`, `codeo.repo` and `codeo.branch`. A container opened through VS Code keeps the bare name `<codename>-home` or `<codename>-<N>` and the shared `<codename>-gh` and `<codename>-git` volumes.

Two repositories whose names give the same codename get the same container, volume and image names, so the second is refused by the repository label: `<name> belongs to repo <label>, not <repo>; nothing was touched`. The `codeo.repo` label is the repository's normalised url without a leading `github.com/`: `<owner>/<name>` for the default github form, and the whole host and path (`gitlab.example.com/<owner>/<name>`) for another host or for an ssh or token url. A container created before the label took this form for such a repository carries the older value and is refused with the same message, naming the older label as the repository it belongs to; re-create it with `--rebuild` or remove it. The repository url's credentials are never put in a label or a message. They remain in the clone's own `origin`, the `docker build` remote, `serve.conf` and the process list, because git needs them there.

**Where the `codeo` command downloads from.** The `codeo` command, and the scripts it downloads, come from the project's own repository on its base branch: `https://raw.githubusercontent.com/<owner>/<repo>/<base>`, where `<base>` is `baseBranch` in the config (default `main`). Commit `.devcontainer/`, `.sbx/` and `.codeo/` to that branch first, then install the command from the project's own copy:

```bash
mkdir -p ~/.local/bin ~/.local/share/man/man1 ~/.local/share/bash-completion/completions ~/.local/share/zsh/site-functions && curl -fsSL -o ~/.local/bin/codeo https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo && chmod +x ~/.local/bin/codeo && curl -fsSL -o ~/.local/share/man/man1/codeo.1 https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo.1; ~/.local/bin/codeo completion bash > ~/.local/share/bash-completion/completions/codeo && ~/.local/bin/codeo completion zsh > ~/.local/share/zsh/site-functions/_codeo
```

`CODEO_RAW_URL` names another base URL to download from, and `CODEO_REPO_URL` another repository to clone; in a rendered script their defaults are the project's own.

**One `codeo` command per machine.** The install line puts the command at `~/.local/bin/codeo`, the same name and path as codeo's own command and as every other adopted project's, and the command carries its project's codename and repository. Installing another project's command at that path replaces the first, and `codeo` on `PATH` is whichever project's command was installed last: `codeo issue 5` then works on that project's repository and `codeo rm 5` removes that project's `<codename>-5`. To work with two projects, install each command under its own file name, for example the same line with `-o ~/.local/bin/<codename>` and `chmod +x ~/.local/bin/<codename>`, leaving out the two `completion` redirects at the end of the line (they run `~/.local/bin/codeo` and write the fixed files `completions/codeo` and `site-functions/_codeo`, which belong to the command named `codeo`). Renaming the file is enough: the command keeps its files in `~/<codename>` (one directory per codename, unless `CODEO_HOME` says otherwise) and `codeo update` replaces the file it runs as. The command's messages and the `codeo rm <N>` that a workflow prints still say `codeo`; type the renamed command in its place.

**The repository must be public.** The image is built from the clone's own `.devcontainer` when the script runs from, or `codeo` is started in, a clone that qualifies (see *Which Dockerfile a build uses*; a clone is used only when `CODEO_REPO_URL` is not set), and otherwise from the Git URL. The image build (`https://github.com/<owner>/<repo>.git#<ref>:.devcontainer`), the container's clone and the downloads above fetch without credentials, so for a private repository the install line, `codeo issue <N>`, `codeo update` and the container's clone fail with no explanation. `CODEO_CONTEXT` (the `.devcontainer` directory of a local clone) builds the image without fetching it, as does the local-checkout build, but the container still clones from `CODEO_REPO_URL` with no credentials, so a private repository's container still fails at the clone. `CODEO_RAW_URL` can name a server that serves, without credentials, the base `codeo update` fetches the six scripts, `codeo` and `SHA256SUMS` from (a missing `SHA256SUMS` is one note and the downloads go unverified; the man page `.devcontainer/codeo.1` is skipped with a note when it is missing), and a script already in `CODEO_HOME` is not downloaded again. The sandbox route's clone is made by the host's own `git`. codeo does not test a private repository and has no authenticated fetch.

**Where the `codeo` command keeps its files.** `CODEO_HOME` defaults to `~/<codename>`, and the codename defaults to the repository's name, so a project cloned to `~/<codename>` (the repository's name made to fit the rule, unless it is set) makes `home`, `issue`, `shell`, `open`, `list`, `default`, `update`, `go` and the sandbox forms of `rm` and `done` stop with "is a git checkout; set CODEO_HOME" (`help`, `--version` and a container's `rm` and `done` do not). Keep the project's clone elsewhere, or set `CODEO_HOME`.

**The home checkout.** The clone `/codeo:setup --containers` or the wizard ran in is a home checkout only under that name (see *Roles and the guard*): On the host, a clone is a home checkout when its folder is named `<codename>-home`, it holds no lock and it is on the base branch; a host clone with no lock in a differently named folder reads as `stray`, and the home skills (`/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`, `/codeo:wiki` (once the project has added its role-guard overlay for it)) are refused there. Both ways end by printing the name the folder needs and whether the current one has it; rename or re-clone the folder when it does not.

**An example.** `examples/csharp-angular/` shows a Dockerfile toolchain section (`examples/csharp-angular/.devcontainer/Dockerfile`) and suites (`examples/csharp-angular/codeo-suites.json`) for a C# API, an Angular web app and Kubernetes manifests, with `api/`, `k8s/`, `web/` (the generated Angular app, shipped as is), `examples/csharp-angular/scripts/generate-web.sh` (which regenerates it) and `examples/csharp-angular/scripts/run-suites.sh` beside them. [docs/container-templates.md](../docs/container-templates.md#the-c--angular-example) lists the files and the steps to use them. The example has not been built by this repository's tests, which use stub commands in place of .NET, Node and Docker. `examples/csharp-angular/scripts/host-run.sh` checks it end to end on a host with Docker; [docs/container-templates.md](../docs/container-templates.md#the-c--angular-example) has the details.

## Removing a finished container

Nothing inside a container removes a container. After a finished close, `/codeo:close` prints `codeo rm <N>`, which removes the issue's container, its volume and its image on the host that holds it (with a pool of hosts, `codeo rm` finds that host and runs the removal there; see *A pool of hosts*), and only when the lock's `volume:` is the container of the lock's own issue; the command is one line that runs in a bash shell on the host (Linux, macOS, or WSL2 on Windows). Both commands also print a sentence with the `docker` commands to run by hand when `codeo` is not installed. `/codeo:cleanup`, which runs in a home checkout, lists the other finished issues' containers the same way: it proves five things for each issue (the issue is closed, its pull request is merged, its branch is gone from origin, no branch still carries its dossier, and the issue holds no lease and waits for none on the intake branch) and prints `codeo rm <N>` only for an issue that passes all five, built from this project's overlay; a pull request whose head branch name is missing fails the branch proof. Origin cannot show whether a clone holds unpushed work or whether the workflow ended in that container, so a lease the issue still holds is the one trace of an unfinished close, and it lists the issue as not proven.

After `/codeo:close` finishes, the container holds no lock and is `stale`, so `/codeo:triage`, `/codeo:cleanup` and `/codeo:wiki` (once the project has added its role-guard overlay for it) run in a home checkout (the host clone named `codeo-home`, or the `codeo-home` container), and the finished close's closing block names it. The removal command is printed only for a workflow hosted in a container or an sbx sandbox. For a sandbox (a lock with `sandbox:`) `/codeo:close` prints the same `codeo rm <N>`, which runs `bash codeo-sandbox.sh end <N>`; `.sbx/README.md` describes that route.

After a stash `/codeo:close` prints no removal command. The resume, `/codeo:init #<N>` in a home checkout, opens a new `codeo-<owner>-<N>` container, and two containers cannot share a name (Docker reports `name already in use`), so remove the old one first, on the host, with `codeo rm <N>`, once `git status` in it shows nothing unpushed (by hand: `docker rm -f codeo-<owner>-<N>; docker volume rm codeo-<owner>-<N>`). The command-line route needs the same removal before `bash codeo-container.sh issue <N> <branch>` opens the resumed workflow; without it `issue` refuses the existing container.

After an abandon it prints none either. With the branch kept, the container holds nothing the branch lacks and may be removed on the host with `codeo rm <N>` (by hand, the same `docker rm -f` and `docker volume rm` commands). With the branch deleted, the container holds the only copy of the work: do not remove it. `/codeo:triage` runs in a home checkout in both cases.

`/codeo:cleanup` lists finished issues only, those with a `.codeo/done/<N>` entry on the base branch, so it never lists a stashed or abandoned one.

**The ownership gate.** The caller is the GitHub login `gh api user` answers on the host. With no login (`gh` missing or signed out) `codeo list` (only when `docker` is installed and answers), `home`, `open`, `rm`, `shell` and `issue` (these four except with `--sandbox`; `issue` also except when `codeo default sandbox` saved the sandbox as the default and `--container` is not given), and `codeo serve install`, `serve check`, `serve uninstall`, `serve add` and `serve remove` print `cannot tell who you are: gh could not answer. Sign in with gh auth login; on a macOS host reached over ssh the token must not sit in the locked login keychain (gh auth login --insecure-storage)` and do nothing, except that `serve uninstall` has already removed its `authorized_keys` line, `serve.conf` and `docker-config/config.json`, and leaves the volume, and `serve.known_hosts`, `pool.conf` and `pool.known_hosts`, which it never removes; `home` and `shell home`, and `issue` unless it starts a sandbox, stop with `Docker is not available` before they ask, when Docker is missing or does not answer; `serve hosts`, `authorize`, `deauthorize` and `holds` do not ask `gh`, and neither does `serve uninstall` on a worker. `CODEO_OWNER` does not choose the owner; when it is set and a command refuses, the refusal is preceded by `note: CODEO_OWNER is ignored; you act as your GitHub login, <login>`. A container belongs to the owner in its `codeo.owner` label and to the repository in its `codeo.repo` label (`<owner>/<name>`, lowercase). `codeo rm`, `codeo shell`, `codeo open`, and `codeo home` and `codeo issue` (`--rebuild` included) read both with `docker inspect`, which changes nothing, before they start, restart, stop or remove anything. A container whose owner label is not the caller's login (in any case), or that belongs to another repository, is refused with exit 1 and nothing touched: `codeo-<owner>-<N> belongs to <other>; nothing was touched (pass --override "<words>" to act on it anyway)`. A label `docker inspect` cannot read is refused too (`could not read the owner of <name>; nothing was touched`). `rm --force` lifts the check for unpushed work, not this refusal (`shell`, `home` and `issue` have no `--force`). When no container is listed, `codeo rm <N> --force` reads the labels of the volume the same way before removing it and its image, and refuses a volume of another owner or repository, or one it cannot read; a volume with no owner label is refused too. The repository is `CODEO_REPO_URL` when set, else the project's own. Two owners whose names make the same slug are told apart, for the container and its `/workspaces` volume, by the raw label, and the second is refused; the `gh` and `git` credential volumes (`codeo-gh-<slug>`, `codeo-git-<slug>`) carry no label and are shared by owners with the same slug.

**The override.** `--override "<words>"` on `codeo rm`, `codeo shell`, `codeo open` and `codeo issue` (`--rebuild` included) acts on another owner's container once. Before anything is started, stopped, built or removed, `codeo` runs `codeo-track.sh override`, which appends `- <date> — override: <login> over <owner>: "<words>"` to the issue's tracking comment, once per command. When the record cannot be written, or `codeo-track.sh` is missing and cannot be fetched, nothing is touched and the command exits 1. The words must hold a character that is not white space. `--force` never takes the place of `--override`. `home` has no `--override`: it is always the caller's own container. A sandbox carries no owner, so `--override` with `--sandbox` (or with a sandbox default) is a usage error. When a pool host holds the container, `--override` is not forwarded to it: `codeo` stops and says to run the command on that host. An overridden rebuild keeps the original owner's label and credential volumes.

`codeo rm <N>` removes a container from the host, so the commands below need not be typed. It starts a stopped container, runs `git fetch --prune origin` in `/workspaces/codeo-<N>` through `docker exec` (so a branch deleted on origin is not still counted as pushed), then looks for work that exists only in the container and refuses when it finds any of these, listing up to 10 lines of each:

- uncommitted or untracked files (`git status --porcelain --untracked-files=normal`, so an untracked file counts whatever `status.showUntrackedFiles` says; a file the repository ignores does not);
- stashes (`git stash list`);
- a detached HEAD that no `origin` branch contains;
- commits on a local branch that are on no `origin` branch and under no pull-request head (`git rev-list --branches --not --remotes=origin`, after `git fetch origin '+refs/pull/*/head:refs/remotes/origin/pr/*'`). A squash-merged issue, whose branch `/codeo:close` deleted on origin, is therefore clean: its commits are under the pull-request head, and a detached HEAD under one counts as delivered too.

A container `codeo` does not know it started (one that was running, or any container when `docker ps -a` failed, because `codeo` then cannot tell) is read a second time, except when `docker inspect` failed and `--force` was not given (see below). When the first read finds nothing, `codeo` runs `docker restart` on it, which ends any shell or agent attached to the container, and reads it again without fetching; a change found then refuses the removal and the container is left running. A container `codeo` knows it started is read once. The restart narrows the window in which a write lands between the check and the removal; it does not close it, because a `docker exec` started in the second after the restart can still slip through. A restart that fails is a check that could not run, and the container may then be left stopped.

A refusal removes nothing and names `codeo rm <N> --force`. When the check cannot run (the container will not start, either fetch fails, the restart fails, or an `exec` fails) it also removes nothing, and says how to remove the container by hand. In both cases a container `codeo` knows it started is stopped again first, and when that `docker stop` fails `codeo` prints `codeo: could not stop codeo-<owner>-<N> again; it is left running`. `--force` skips the refusal, prints what it did not keep, and removes also when the check cannot run, saying so. `--force` prints no stop-failure line: the container is removed, and when `docker rm -f` fails and the container is still listed (or the listing fails) that failure is the removal's own error, `could not remove container codeo-<owner>-<N>`. A clean container is removed without it.

Before the check above reads or restarts anything, `codeo` asks `docker inspect` what is mounted at `/workspaces` in the container (it works on a stopped container), then reads the repository. When `docker inspect` fails and `--force` is not given, the container is read once, not restarted, and nothing is removed, so no shell or agent is ended for a refusal. A container `codeo` knows it started for that read is stopped again, so the refusal leaves it as it found it; when that `docker stop` fails, `codeo` prints `codeo: could not stop codeo-<owner>-<N> again; it is left running` and the refusal is otherwise unchanged (if `docker ps -a` itself fails, `codeo` cannot tell, and a stopped container it started is left running). A refusal after the restart can still come from the second read, a failed restart, a failed `docker rm` or a failed `docker volume rm`. The check above speaks for the volume only when that is the named volume `codeo-<owner>-<N>`. When `/workspaces` is anything else (a bind mount, another volume, none), the container and the image are removed, the volume `codeo-<owner>-<N>` stays, and one line says so and names `docker volume rm codeo-<owner>-<N>`; with `--force` the volume is removed too, and a line says that what `/workspaces` mounts was not checked as the volume. When `docker inspect` fails, `codeo` removes nothing and says how to remove the container by hand; with `--force` the container is restarted and read twice as usual, and it says it could not check what `/workspaces` mounts and removes the volume anyway.

The removal is `docker rm -f codeo-<owner>-<N>`, `docker volume rm codeo-<owner>-<N>` and `docker rmi codeo-dev:codeo-<owner>-<N>`. A failed container or volume removal stops with an error (a volume failure says the container is already removed), and a failed image removal is only a warning, `codeo: warning: could not remove image codeo-dev:codeo-<owner>-<N>`, given when the container or the volume was removed. With `--force`, a container that is already gone is not an error: its volume and image are still removed. The last line reports only what was removed. When the container and the volume both went it is `removed codeo-<owner>-<N> (the Claude Code login on its volume is gone with it)`; otherwise it lists what did go, for example `removed container codeo-<owner>-<N>, image codeo-dev:codeo-<owner>-<N>`. When none of the three existed it is the error `nothing named codeo-<owner>-<N> to remove`.

```mermaid
flowchart TD
    A["codeo rm N, container"] --> O{"ownership gate: docker inspect reads the labels owner and repo"}
    O -- "another owner or repository, or a label that cannot be read, --force or not" --> Q0["refuse: nothing started, stopped or removed"]
    O -- "yours" --> M["docker inspect: what is mounted at /workspaces"]
    M --> B["start if stopped; fetch --prune origin; fetch pull-request heads"]
    B -- "no such container, no --force" --> Q["refuse: nothing removed (a container codeo knows it started for the read is stopped again, or reported as left running when the stop fails)"]
    B -- "no such container, --force" --> G
    B --> C{"read: status --untracked-files=normal, stash, detached HEAD, unpushed"}
    C -- "dirty" --> R["no --force: refuse; --force: say what is not kept"]
    C -- "cannot run" --> X["no --force: refuse; --force: say it could not check"]
    C -- "clean, codeo knows it started it" --> F
    C -- "clean, not known to be started by codeo, inspect failed, no --force: no restart" --> Q
    C -- "clean, not known to be started by codeo, inspect ok or --force" --> D["docker restart: ends attached shells and agents"]
    D -- "restart failed" --> X
    D --> E{"read again, no fetch"}
    E -- "dirty" --> R
    E -- "clean" --> F{"what M found at /workspaces"}
    R -- "--force" --> F
    X -- "--force" --> F
    R -- "no --force" --> Q
    X -- "no --force" --> Q
    F -- "volume codeo-OWNER-N" --> G["docker rm -f, volume rm, docker rmi"]
    F -- "anything else, --force" --> G
    F -- "anything else, no --force" --> H["remove container and image, keep the volume (and say so when it exists)"]
    F -- "inspect failed, --force" --> G
    F -- "inspect failed, no --force" --> Q
    G -- "docker rm -f failed (with --force, only when the follow-up docker ps -a listing fails or still lists the container), or volume rm failed and the volume still exists" --> Y["error: could not remove container or volume codeo-OWNER-N"]
    H -- "docker rm -f failed" --> Y
    G --> Z["last line: what was removed; or nothing named codeo-OWNER-N to remove"]
    H --> Z
```

For a sandbox `codeo rm <N> [--force]` runs `bash codeo-sandbox.sh end <N> [--force]` (see `.sbx/README.md`). When that exits non-zero, `codeo` adds one line to stderr after the script's own output. Without `--force` it is `codeo rm <N> --force removes it anyway; its unpushed commits are kept in <CODEO_HOME>/codeo-<N>, its uncommitted work is not`, and only when the script refused over unpushed or uncommitted work, not when it could not read or reach the sandbox (the script's own `codeo-sandbox: ` line says what went wrong and, where a command applies, names it: `sbx rm --force codeo-<N>` when nothing in the sandbox could be read,
`end <N> --force` when the fetch left no branches, after which `codeo` adds `codeo: codeo rm <N> --force removes it anyway`, because `end <N> --force` is not a command a `codeo` user can type).
The refusals for a sandbox that does not exist (`no sandbox codeo-<N>`), a failed `sbx ls` (`could not list sandboxes with <sbx>`), a missing clone, a failed `git fetch origin`, the pull-request heads, reading the refs of the clone (`could not read the refs of <dir>, nothing removed`), listing the commits, checking for uncommitted work or the final `sbx rm` (`could not remove codeo-<N>`) name no command. Fixing what failed and running it again is the remedy, except for the first and the third. After `no sandbox codeo-<N>` nothing is left to remove. For a missing clone, running it again fails the same way, because the script refuses at the missing clone with or without `--force`, and the way out is `sbx rm --force codeo-<N>` (it discards whatever the sandbox holds); `codeo rm <N> --force` prints that command after the script's line when `sbx ls` still lists the sandbox. With `--force` it is `to remove it anyway, discarding whatever it holds: sbx rm --force codeo-<N>`, added only when `sbx ls` still lists `codeo-<N>` (or cannot list, or no `sbx` program is installed) and the script's own message does not already name `sbx rm --force codeo-<N>`; after `no sandbox codeo-<N>` or `removed codeo-<N>, but could not … its refs` it adds nothing.

The two `/codeo:` commands above only print, and what they print is `codeo rm <N>`. That command serves a container opened from the command line too; removing its volume also removes its Claude Code login. Without the `codeo` command the same removal, by hand, is `docker rm -f codeo-<owner>-<N>; docker volume rm codeo-<owner>-<N>; docker image rm codeo-dev:codeo-<owner>-<N>`. Run the commands in a shell on the host, and run `git status` in that clone first: unpushed work is lost with the volume. The home container has no container engine on purpose and no Docker socket is mounted into it; the only thing it can ask the host to do is start an issue container ([Starting an issue's container from the home container](#starting-an-issues-container-from-the-home-container)), so the removal needs the host.

## The tracking comment

Each issue carries one comment, found by its marker `<!-- codeo:tracking -->` at the start of a comment body, written by the repository's owner, a member or a collaborator (the oldest such comment wins; two first creations at the same moment converge by merging into the oldest and deleting the newer), that records its branch, containers, images, volumes and sandboxes and when each was removed; [The tracking comment](../docs/home-checkout.md#the-tracking-comment) shows the table. `.devcontainer/codeo-track.sh` writes it with `gh api` (it needs `gh`, `hostname` and `date`, runs on bash 3.2 and never needs `jq`):

- `codeo-track.sh add <N> <kind> <name>` records a row `active`; a second identical `add` changes nothing. `<kind>` is `branch`, `container`, `image`, `volume` or `sandbox`.
- `codeo-track.sh mark <N> <kind> <name> removed|deleted` sets the `active` row's status and its removal time; `deleted` is for a `branch` only. For a kind other than `branch` it changes only the rows of this host. When no row matches, it prints one `track:` note and changes nothing.
- `codeo-track.sh confirm <N> [--yes] [--local <text>]` lists the `active` container and sandbox rows, and the text given by `--local` (`codeo-sandbox.sh` passes it when `docker` lists a container `codeo-<N>` here), and asks `Create another? [y/N]`. It exits 0 to go on and 1 to stop; without a terminal it stops unless `--yes` is given.

Each edit re-reads the comment just before it writes and, when the comment changed since it was read, merges again; it then writes, reads the comment once more to check that its own row is there, and writes again when another writer erased it. That is at most 5 attempts, and a comment that keeps changing ends in exit 3 with a `kept changing` line and the record left to do by hand. A check that cannot read the comment ends in exit 3 with a `could not verify` line. GitHub's comment API has no compare-and-swap, so the check cannot rule out a row erased by another writer's write that lands after this writer's last check; compare the comment with the issue's containers when in doubt. `confirm` refuses an unreadable comment (exit 1, `track: could not read the tracking comment for #<n>; not going on`) whatever `--yes` and `--local` say. `add` and `mark` exit 0 when the row was recorded or there was nothing to do, 3 when it could not be recorded (one `track:` line names the row to add by hand) and 2 on bad usage. The line ends the failed step with `(gh: <what gh answered>)`, the first line of `gh`'s message with credentials replaced by `<redacted>` (a GitHub token, by its `ghp_`-style or `github_pat_` prefix; the word after `Bearer`; everything after `Authorization:` to the end of the line, with a `Bearer`, `Basic` or `token` scheme word kept, whether the header name is quoted (`"Authorization":`) or has spaces before the colon, except that the value is kept when the name `Authorization` occurs once on the line, unquoted and with at most one space on either side of the colon, and what follows to the end of the line is three or more words of lowercase letters (optionally followed by ` (HTTP nnn)`) whose first word is not `bearer`, `basic` or `token`; a line with the name twice, or a quoted name, is always redacted, so a credential written as three or more such lowercase words is not recognised; 20 or more token characters after `token`, with a quote allowed between them, unless they start like a file path (`/`, `.` or `~`); everything from `://` of a URL up to the last `@` before the first `/` or space; when a `:` comes before that `/`, up to the last `@` before the next space, so a password may hold a `/` or an `@`, and a URL with a port and a later `@` also loses its host, port and path (`https://host:443/x?q=a@b.com`); and any run of 40 or more hex digits, so a commit SHA in the message is hidden too) and cut at 200 characters; a refused write (HTTP 403 or 404) adds `; a fine-grained token needs Issues: Read and write` inside the parentheses, and with no `gh` message the line has no parentheses. A failed record never fails a creation or a removal: the scripts ignore the status, and each prints `note: the tracking comment was not updated (track <subcommand> exited <rc>); see the track: line above`. When `codeo-track.sh` is not beside a script, the script prints one `note:` line and records nothing. The environment variables `CODEO_REPO_URL`, `CODEO_TRACK_HOST` and `CODEO_TRACK_NOW` replace the repository, host name and clock; `CODEO_TRACK` names the tracker for `codeo`, `codeo-container.sh` and `codeo-sandbox.sh`, the scripts that call it. The repository is `CODEO_REPO_URL`, else the `origin` of the checkout the tracker runs in, else the upstream default. `codeo`, `codeo-container.sh` and `codeo-sandbox.sh` run the tracker with `CODEO_REPO_URL` set to the repository they clone from (the variable, else the upstream default), so they record against it whatever directory they run in; the checkout's `origin` is read only when the tracker is run directly inside a checkout. A table with a malformed row (not exactly six cells, an unknown kind or an unknown status) is reported in one `track:` line and left untouched.

`codeo issue <N>`, `bash codeo-container.sh issue <N> <branch>` and `bash codeo-sandbox.sh issue <N> <branch>` take `--yes`. A missing `codeo-<N>` container and a new sandbox are created only after `confirm`. With an `active` container or sandbox row on record for the issue (or a local container of the name), the warning lists it and asks; `--yes` answers yes, and a non-interactive run without `--yes` stops. A rebuild of an existing container asks nothing and leaves the image row alone. A container that already exists on this host is refused with a warning line first.

```mermaid
sequenceDiagram
    participant Init as /codeo:init (home)
    participant Host as codeo / codeo-container.sh / codeo-sandbox.sh (host)
    participant Trk as codeo-track.sh
    participant GH as issue #N comment
    Init->>Trk: add N branch <branch>
    Trk->>GH: find marker, else POST; else PATCH the table
    Host->>Trk: confirm N [--yes] [--local ...]
    Trk->>GH: read active rows
    Trk-->>Host: warn and ask (stop when non-interactive without --yes)
    Host->>Trk: add N container / image / volume / sandbox
    Note over Host,Trk: codeo rm N, or codeo-sandbox.sh end N, then
    Host->>Trk: mark N <kind> <name> removed
    Init->>Trk: (at /codeo:close) mark N branch <branch> deleted
```

`codeo rm <N>` marks the container, its volume and its image `removed` as each goes (and `codeo-sandbox.sh end <N>` the sandbox), on the host where it runs. A removal done by hand with `docker` leaves the rows `active`. `/codeo:close` marks the branch `deleted` after it deletes the remote branch; a kept branch stays `active`.

## The folder rule

The clone folder is the Docker name of a container opened through VS Code (`runArgs` `--name=${containerWorkspaceFolderBasename}`). Docker accepts names that match `[a-zA-Z0-9][a-zA-Z0-9_.-]+` and refuses anything else before any script runs, so a container cannot start with another folder and the start script never gets to report it. Use the folders above; if you typed another, remove the container and clone again with the right folder.

A container opened from the command line is named by the script, from its owner and its number, not by a folder, so this rule cannot be broken there.

The Docker name of a container opened through VS Code is the folder's name, so two containers whose folders share a name cannot both exist, also while the first is stopped. This happens when a host folder is opened with **Reopen in Container** from two paths with the same last name (`~/a/codeo` and `~/b/codeo`): Docker reports `name already in use`. Give one of them another folder name, or use the named-volume flow above, whose folders `codeo-home` and `codeo-<N>` never clash.

## Rebuilding

A container created before the name was the clone folder alone has a different Docker name. Rebuild it once to get the new name. If Docker reports that the name is already in use, a container with that name is left over: remove it with `docker rm <name>` and open the container again. The same message also means a second container with the same folder name: see *The folder rule*.

A container created before the move to Ubuntu 26.04 is still on the older image. Rebuild it once (**Dev Containers: Rebuild Container**) to get the new one. The clone and the `codeo-gh` and `codeo-git` volumes are kept. Expect all of `~/.claude` to be lost on a rebuild (the Claude Code login, past sessions and user settings), because it is not on a volume: run `claude auth login` again, and the start script reinstalls the plugins.

A container opened from the command line is rebuilt with `bash codeo-container.sh home --rebuild` or `bash codeo-container.sh issue <N> <branch> --rebuild`; with the `codeo` command, `codeo home --rebuild` or `codeo issue <N> [<branch>] --rebuild`. A rebuild runs in this order: the ownership check, the image build, the volume check, the removal of the old container, the creation of the volume when it is missing, and the new container. The image is built before the old container is removed, so a failed build, or a volume the check refuses, leaves the old container as it was. The volumes are kept: the clone, `/workspaces/.claude` (the Claude Code login and sessions), `codeo-gh-<owner>` and `codeo-git-<owner>`. A volume is created with the labels `codeo.owner`, `codeo.repo` and `codeo.branch`, and an existing one is reused only when all three match the caller, the project and the branch; a volume that belongs to another owner, repository or branch is refused with `volume <name> belongs to <owner> (repo <repo>, branch <branch>); not reused: docker volume rm <name> once nothing in it is needed`, and a volume whose labels cannot be read with `could not read the labels of volume <name>; not reused`. The command-line route also needs the old container and volume removed before `issue` opens a resumed workflow of the same number: `docker rm -f codeo-<owner>-<N>; docker volume rm codeo-<owner>-<N>`.

A container whose Dockerfile differs from the clone's, or that records none, is reported at start and by `/codeo:doctor`; a command-line rebuild is the fix, and it records what it built from (see *What the image records*).

### Containers with no owner

A container or volume with no `codeo.owner` label is refused by `codeo rm`, `codeo shell`, `codeo open`, `codeo home` and `codeo issue` (`--rebuild` included), and `--force` and `--override` do not lift the refusal: `<name> has no owner label (made before containers had an owner, or opened by VS Code); nothing was touched. If it is yours, inspect it with docker inspect <name> and remove it with docker rm <name>`. `codeo list` shows such a container with the kind `unowned`. A container whose label names the OS user rather than the caller's GitHub login is another owner's. A container opened through VS Code has no label: remove it with `docker rm` or from VS Code.

A volume with no owner label is refused with `volume <name> has no owner record; not reused: docker volume rm <name> once nothing in it is needed`.
