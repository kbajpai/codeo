# Installing

What codeo needs on your machine, the one command that installs it, and its options.

[README](../README.md)

## Requirements

- bash 4.3 or later
- `grep` and `git` (2.31 or later for the scoped private-repository credential helper; older git ignores `GIT_CONFIG_COUNT`, so private repositories there need `gh auth setup-git` or a credential helper in `~/.gitconfig`)
- `curl`, `cmp` and `sha256sum` or `shasum`, which the host command half uses
- `jq`, only for the plugin half
- `gh`, the GitHub CLI, only for the plugin half (`--cli-only` needs it only to read `gh auth token --hostname github.com`; a `GH_TOKEN` or `GITHUB_TOKEN` does without it); board use also needs `gh project`, which reads GraphQL, so the token must be allowed to use it
- `claude` (Claude Code) or `agy` (the Antigravity CLI), only for the plugin half; one is enough, and `agy` alone needs no `claude`

`jq`, `gh` and the engine's CLI are needed only to install the plugins. The installer checks the tools its mode needs in one run and names every missing or too old tool it can find before the release is resolved (`sha256sum` or `shasum` is checked once `SHA256SUMS` is fetched); `/codeo:doctor` checks bash, `jq` and `git`, its `gh-auth` check covers `gh`, and it never runs `claude`. The installer installs none of them: use your system's package manager, then run it again.

## Installing

One command installs the `codeo` host command, with its man page `codeo(1)`, its bash and zsh completions and its seven helper scripts, and, when `claude` or `agy` is on `PATH`, codeo and the superpowers plugin it builds on, for you, in every project ([which of the two](#the-engine-claude-or-agy)):

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash
```

It installs the latest release, which is the highest `vX.Y.Z` tag of the repository. The host command half runs first, then the plugin half. Claude Code or `agy` sessions that are already open need a restart to load the plugins. It prints one `install:` line per step, between the lines `claude` or `agy` prints itself. On a host with neither `claude` nor `agy`, it installs the host command alone and prints once `install: host Claude plugins skipped: claude is not installed (the containers install their own)`.

```mermaid
flowchart TD
  A[parse args] --> B{prerequisites by mode}
  B -- fail --> X[name the missing tools, exit 1]
  B --> L{CLI wanted and the command at ~/.local/bin/codeo is not codeo's own?}
  L -- yes, no --replace-command --> R[refuse: exit 1, nothing fetched or written]
  L -- no, or --replace-command --> C[resolve release once]
  C --> S{default mode, no engine named,<br/>neither claude nor agy?}
  S -- yes --> I[one skip note]
  S -- no --> D
  I --> D{CLI wanted?}
  D -- yes --> E[stage: fetch and verify, generate completions]
  E -- refusal --> Y[exit 1, nothing written]
  E --> F[place files, codeo last, undo on a failed move]
  D -- no --> G
  F --> G{plugins wanted?}
  G -- yes --> H["superpowers, then codeo,<br/>for each engine: claude, agy or both"]
  G -- no --> J[summary]
  H --> J
```

A plain run prints the release, then (on a host with neither `claude` nor `agy`) one note that the plugins were skipped, then one line for each host command file it writes (`codeo` is moved into place last on disk so a failure never leaves a new command beside old helpers, and its `wrote` line prints first in the list below). When `~/.local/bin` is not on `PATH` it prints two lines that say how to add it, and when it writes the man page or a completion for the first time it prints one line pointing at the shell setup (replacing a broken symbolic link counts as first time); its summary joins to the plugin summary. On a host with neither `claude` nor `agy`:

```
install: release v1.3.0
install: host Claude plugins skipped: claude is not installed (the containers install their own)
install: wrote /home/you/.local/bin/codeo
install: wrote /home/you/codeo/codeo-container.sh
install: wrote /home/you/codeo/codeo-sandbox.sh
install: wrote /home/you/codeo/codeo-host.sh
install: wrote /home/you/codeo/codeo-track.sh
install: wrote /home/you/codeo/codeo-serve.sh
install: wrote /home/you/codeo/codeo-pool.sh
install: wrote /home/you/codeo/codeo-worktree.sh
install: wrote /home/you/.local/share/man/man1/codeo.1
install: wrote /home/you/.local/share/bash-completion/completions/codeo
install: wrote /home/you/.local/share/zsh/site-functions/_codeo
install: ~/.local/bin is not on your PATH; add this line to your shell profile:
install: export PATH="$HOME/.local/bin:$PATH"
install: for man codeo and tab completion, set your shell up once: see https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#3-install-the-codeo-command
install: done - codeo command v1.3.0
```

Run it again at the same release and it exits 0 and no file's modification time moves. It prints the release line, the skip note (with neither CLI), the two `PATH` lines while `~/.local/bin` is still not on `PATH`, and then `install: nothing changed - codeo command v1.3.0` (with the plugins, `install: nothing changed - codeo command v1.3.0, codeo v1.3.0, user scope, superpowers 7.0.2`).

The host command transcripts on this page come from `v1.3.0`, a release that publishes every file; the `--plugin-only` transcripts from `v1.0.13` and `v1.0.14`. A release before v1.1.0 prints the note that it publishes no `SHA256SUMS`, the notes for the files it lacks and the notes about the completions that the transcripts leave out. A release that lacks `codeo-serve.sh`, `codeo-pool.sh` or `codeo.1` and does not list it in its `SHA256SUMS` prints `install: <file> is not in <tag>; skipped` for each one it lacks and installs the rest, and a release that publishes no `SHA256SUMS` prints the note described below.

<details>
<summary>What the plugin half prints (the whole output of a `--plugin-only` run)</summary>

```
install: release v1.0.14
Adding marketplace…SSH not configured, cloning via HTTPS: https://github.com/obra/superpowers-marketplace.git
Refreshing marketplace cache (timeout: 120s)…
Cloning repository (timeout: 120s): https://github.com/obra/superpowers-marketplace.git
Clone complete, validating marketplace…
Cleaning up old marketplace cache…
✔ Successfully added marketplace: superpowers-marketplace (declared in user settings)
Installing plugin "superpowers@superpowers-marketplace"...✔ Successfully installed plugin: superpowers@superpowers-marketplace (scope: user)
install: superpowers installed (user scope)
Adding marketplace…SSH not configured, cloning via HTTPS: https://github.com/kbajpai/codeo.git
Refreshing marketplace cache (timeout: 120s)…
Cloning repository (timeout: 120s): https://github.com/kbajpai/codeo.git (ref: v1.0.14)
Clone complete, validating marketplace…
Cleaning up old marketplace cache…
✔ Successfully added marketplace: codeo (declared in user settings)
Installing plugin "codeo@codeo"...✔ Successfully installed plugin: codeo@codeo (scope: user)
install: codeo v1.0.14 installed (user scope)
install: done - codeo v1.0.14, user scope, superpowers 7.0.2
install: restart any Claude Code sessions already open to load the plugins
```

</details>

The `codeo` host command opens the containers from a terminal; the [quick start](quickstart.md) walks through installing it from a bare host, and [Installing the `codeo` command](../.devcontainer/README.md#installing-the-codeo-command) has the details.

Run it again with `--plugin-only` and nothing changes:

```
install: release v1.0.14
install: superpowers already installed (user scope), left alone
install: codeo v1.0.14 already installed (user scope)
install: nothing changed - codeo v1.0.14, user scope, superpowers 7.0.2
```

`claude plugin list` shows what is installed:

```
Installed plugins:

  ❯ codeo@codeo
    Version: 1.0.14
    Scope: user
    Status: ✔ enabled

  ❯ superpowers@superpowers-marketplace
    Version: 7.0.2
    Scope: user
    Status: ✔ enabled
```

## The engine: claude or agy

The plugin half installs into the first of these that applies:

1. `--engine claude`, `--engine agy` or `--engine both`.
2. `CODEO_HOST_MODE` (`claude` or `agy`; another value is a usage error).
3. Every CLI on `PATH` that already has codeo, so running the command again updates both when both have it.
4. `claude`, when it is on `PATH`.
5. `agy`, when it is on `PATH`.

A named engine whose CLI is missing stops the run. An `agy` user who also has `claude` on the host names it, by ending the install command with `bash -s -- --engine agy`.

`agy` cannot install a plugin by tag, so the release tag is cloned, checked to be at the tag's own commit, and installed with `agy plugin install` over any installed codeo, which is never uninstalled first: a failed clone or install keeps what is there, and a codeo already at the release's version is left alone. superpowers is installed into `agy` from a verified release tag and commit SHA (`SUPERPOWERS_TAG` / `SUPERPOWERS_SHA`) of `https://github.com/obra/superpowers` when it is absent (and in Claude Code via `obra/superpowers@<tag>` after verifying the tag and installed marketplace commit SHA). `agy` has no scopes: `--scope` applies to Claude Code only, and `--scope project` in a run that installs into `agy` only is a usage error. The `codeo` command has its own setting for which engine it runs, [`codeo engine`](../.devcontainer/README.md#running-on-claude-or-agy), which the installer does not read.

## Options

`--version` installs a release other than the latest (`v1.0.13`, or `1.0.13`). The installer checks the tag exists before it changes anything. Asking for a different version than the one installed replaces it; [docs/updating.md](updating.md) shows what that prints, including a downgrade:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --version v1.0.13
```

`--engine claude|agy|both` chooses where the plugins go ([above](#the-engine-claude-or-agy)). `--cli-only` installs the `codeo` host command alone: it never requires `claude`, `agy`, `jq` or `gh` (`gh` is consulted only to look for a token), and it cannot be combined with `--plugin-only`, `--scope` or `--engine`. `--replace-command` replaces `~/.local/bin/codeo` even when it is not codeo's own command or is a broken symbolic link (see below), and cannot be combined with `--plugin-only`. `--plugin-only` installs the plugins alone, and is the mode that touches nothing outside the engine's own configuration: it needs `grep`, `jq`, `git`, `gh` and the engine's CLI but not `curl`, it does not look at `CODEO_HOME` or `~/codeo`, and it writes nothing under `~/.local`. With neither option the installer installs the host command and, when `claude` or `agy` is on `PATH`, the plugins; with one of them present and any of `jq`, `git`, `grep` or `gh` missing it names every missing tool it can find before the release is resolved, installs nothing and exits 1. When bash 4.3+, `git`, `grep`, `curl`, `cmp` and `sha256sum` or `shasum` are present it ends with `install: nothing was installed. Install the tools above with your system's package manager, or run install.sh --cli-only to install the codeo command alone.`; when bash is older than 4.3 or any of those tools is missing, `--cli-only` could not help, and it ends with `install: nothing was installed. Install the tools above with your system's package manager, then run this again.` In a run that installs into `agy` only (`--engine agy`, `CODEO_HOST_MODE=agy`, or, with no engine named, codeo installed in `agy` and not in Claude Code, or `agy` on `PATH` without `claude`), `--scope project` is the usage error `install: --scope project is for claude, and this run installs into agy only (agy has no project scope): pass --engine claude` (exit 2). With neither CLI, a run with neither `--plugin-only` nor a named engine refuses it with `install: --scope project needs claude (Claude Code), which is not installed` (exit 1; when `claude` is the only thing missing, it advises installing Claude Code rather than a system package).

A plain or `--cli-only` run of a release before v1.0.12 (when given with `--version`, refused before the release is looked up; otherwise before anything is fetched), which publishes no `codeo-host.sh`, is refused with `install: <tag> predates the host command files the installer needs (.devcontainer/codeo-host.sh was first published in v1.0.12); to install that release's plugins run install.sh --plugin-only --version <tag>; nothing changed` and exit 1; `--plugin-only --version <tag>` installs that release's plugins. A required file missing from a later release is refused with `install: <file> is not in <tag>; nothing changed`.

### Private repositories

When the repository is private, install with the token `gh` holds. The installer looks for a token in `GH_TOKEN`, then `GITHUB_TOKEN`, then `gh auth token --hostname github.com` (the github.com login only; a login to another GitHub host is not used), and uses the first that is valid; a value is trimmed of leading and trailing whitespace (a trailing newline included) and used, while one with a space, a quote or another character a token cannot hold inside it is ignored with a note that names the variable. With a token, every release file, `SHA256SUMS` included, comes from the GitHub Contents API with the token on `curl`'s standard input, and git runs under a credential helper for `https://github.com` set for that one command via `GIT_CONFIG_*` (needs git 2.31 or later; on older git, run `gh auth setup-git` first). For `claude` calls, `GH_TOKEN` and `GITHUB_TOKEN` are unset from `claude`'s own process environment and git receives a short-lived mode-`0700` credential helper directory that is removed when the call ends. With no token, the public path is unchanged. A token GitHub rejects (HTTP 401 or 403) is set aside for that file, which is fetched once more from the public URL with no token; when that fails too, a file that is required, or that `SHA256SUMS` lists, ends the run with the 401 or 403 and its hint at the token, while an optional file the release does not list (`codeo-serve.sh`, `codeo-pool.sh`, `codeo.1`) is skipped with a note, as without a token. Fetch the installer itself the same way:

```bash
gh api 'repos/kbajpai/codeo/contents/install.sh?ref=<tag>' -H 'Accept: application/vnd.github.raw' | bash -s -- --cli-only
```

A `SHA256SUMS` that answers 404 to an authenticated request is refused with `could not fetch SHA256SUMS: HTTP 404 (a token without access to kbajpai/codeo also gives 404; set CODEO_NO_GH_AUTH=1 to use the public URL); nothing changed` and exit 1, before any file is written. `codeo update` behaves the same, except that with `CODEO_RAW_URL` set the token is never sent and the downloads are not verified. For releases v1.0.12 and later, a missing `SHA256SUMS` (HTTP 404) is refused even without a token (`install.sh` and `codeo update` fail closed). `CODEO_NO_GH_AUTH=1` makes `install.sh` and every codeo command that talks to GitHub (`codeo update` included) ignore every token source (`GH_TOKEN`, `GITHUB_TOKEN` and `gh auth token`), so the public URLs are used (a private repository then fails, since no token is sent). It is an environment variable only, with no `.codeo/config.json` key.

A project that adopted codeo has its own `codeo` command at `~/.local/bin/codeo`, carrying that project's codename and repository ([docs/setting-up.md](setting-up.md) explains why there is one command per machine). The command at that path is codeo's own only when it has the line `^upd_codename=codeo$` (a whole line, so `upd_codename=codeo2` and a commented line do not count) or no `upd_codename=` line at all (a release before v1.1.0), and in both cases contains `raw.githubusercontent.com/kbajpai/codeo/`, so a fork whose codename is `codeo` but whose repository is its own is not codeo's own. A plain or `--cli-only` run looks at that path first, before the release is looked up and before it fetches or writes anything: a directory (or symbolic link to a directory) is refused with `could not write <path>: it is a directory; nothing was installed`, a broken symbolic link is refused as `is a broken symbolic link` (unless `--replace-command` is given), an unreadable file is refused as `is not readable, so it could not be checked` (never suggesting `--replace-command`), and a file that is not codeo's own (another project's command, a fork's, or a file that is no codeo command, a symbolic link to one included) exits 1, with nothing fetched or written, and prints two lines:

```
install: /home/you/.local/bin/codeo is not codeo's own command (it carries codename acme and repository acme/widgets); nothing was installed
install: to install the plugins alone run install.sh --plugin-only; to replace that command with codeo's own run install.sh --replace-command
```

There are two ways on. `--plugin-only` installs and updates the plugins and leaves the command alone, so an adopted project uses it:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --plugin-only
```

`--replace-command` replaces the command at that path with codeo's own and goes on; on a machine with no command there, or with codeo's own, it changes nothing. When it does replace a command that was not codeo's own, the installer prints these two lines on stdout:

```
install: <path> was not codeo's own command; replaced by codeo's own
install: wrote <path>
```

The host command half writes these files, each with the executable bit where it is a script:

| File | Location |
| --- | --- |
| `codeo` (mode 755) | `~/.local/bin/codeo` |
| The man page `codeo.1` | `~/.local/share/man/man1/codeo.1` |
| The bash completion `codeo` | `~/.local/share/bash-completion/completions/codeo` |
| The zsh completion `_codeo` | `~/.local/share/zsh/site-functions/_codeo` |
| `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo-worktree.sh` (mode 755) | `${CODEO_HOME:-$HOME/codeo}` |

`CODEO_HOME` names the directory the seven helper scripts go in; a relative path is made absolute against the current directory. With `CODEO_HOME` unset and `~/codeo` a git checkout, the installer stops with `install: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in, or run install.sh --plugin-only to install the plugins alone` before it writes anything.

Every file is downloaded into a temporary directory and checked against the release's `SHA256SUMS` before the first one is written. For releases v1.0.12 and later, a missing `SHA256SUMS` (HTTP 404), any other failure to fetch it, a hash that differs, and a file the sums leave out are all refused with `nothing changed` and exit 1. A refusal changes nothing, not even the files that verified. A file that is already identical is left alone, a symbolic link at a destination is replaced by a regular file (if `readlink` fails on a destination link, the run stops before any move with `could not read symbolic link <path>; nothing changed`), and a missing optional file (`codeo-serve.sh`, `codeo-pool.sh`, `codeo-worktree.sh` or the man page of an older release) is skipped with a note, unless the release's `SHA256SUMS` lists it: a listed file that cannot be fetched is refused like any other, with `nothing changed`. Before any move, each existing regular destination is backed up into the temporary stage so a failed move can be undone; an unreadable destination stops the run with `could not back up <path>; nothing changed` and exit 1. The files that differ are written by moving them into place, the helper files first and `codeo` last. When a move fails, the files already moved are put back, any empty directories this run created are removed, and the installer stops with this line on stderr and exit 1:

```
install: could not write <path>; nothing changed
```

When a file cannot be put back either, it stops with this line on stderr and exit 1 (naming each installed destination path, with singular/plural grammar and noting any removed link that could not be restored):

```
install: install failed part-way: <paths> is/are new, <paths> still old; run install.sh again to finish
```

The installer never edits a shell profile: it prints the line to add when `~/.local/bin` is not on `PATH`, and one line pointing at the [quick start](quickstart.md#3-install-the-codeo-command) when the man page or a completion was written for the first time.

`--scope project` installs both plugins for one project instead of for you. Run it inside the project's git repository (any folder in it works); it writes the project's `.claude/settings.json`:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --scope project
```

<details>
<summary>What the plugin half prints for a project install (the whole output of a `--plugin-only --scope project` run)</summary>

```
install: release v1.0.14
Adding marketplace…SSH not configured, cloning via HTTPS: https://github.com/obra/superpowers-marketplace.git
Refreshing marketplace cache (timeout: 120s)…
Cloning repository (timeout: 120s): https://github.com/obra/superpowers-marketplace.git
Clone complete, validating marketplace…
Cleaning up old marketplace cache…
✔ Successfully added marketplace: superpowers-marketplace (declared in project settings)
Installing plugin "superpowers@superpowers-marketplace"...✔ Successfully installed plugin: superpowers@superpowers-marketplace (scope: project)
install: superpowers installed (project scope)
Adding marketplace…SSH not configured, cloning via HTTPS: https://github.com/kbajpai/codeo.git
Refreshing marketplace cache (timeout: 120s)…
Cloning repository (timeout: 120s): https://github.com/kbajpai/codeo.git (ref: v1.0.14)
Clone complete, validating marketplace…
Cleaning up old marketplace cache…
✔ Successfully added marketplace: codeo (declared in project settings)
Installing plugin "codeo@codeo"...✔ Successfully installed plugin: codeo@codeo (scope: project)
install: codeo v1.0.14 installed (project scope)
install: done - codeo v1.0.14, project scope, superpowers 7.0.2
install: restart any Claude Code sessions already open to load the plugins
```

</details>

Commit the file it wrote. This is its content (`jq -S . .claude/settings.json`), and you can write it by hand instead:

<details>
<summary>The content of .claude/settings.json</summary>

```json
{
  "enabledPlugins": {
    "codeo@codeo": true,
    "superpowers@superpowers-dev": true
  },
  "extraKnownMarketplaces": {
    "codeo": {
      "source": {
        "ref": "v1.0.14",
        "repo": "kbajpai/codeo",
        "source": "github"
      }
    },
    "superpowers-dev": {
      "source": {
        "ref": "v7.1.0",
        "repo": "obra/superpowers",
        "source": "github"
      }
    }
  }
}
```

</details>

`ref` pins the codeo release the project uses; write the newest release tag, which `git ls-remote --tags --refs https://github.com/kbajpai/codeo 'v*'` lists. A teammate who opens the folder in Claude Code and trusts it is offered both plugins. A later run that replaces codeo on your machine drops this project's install (see [Updating](updating.md#updating)). To move the project to another release, change `ref` ([Moving a project's pin](updating.md#moving-a-projects-pin)).

`-h` or `--help` prints sectioned help (name, synopsis, description, options, exit status, environment and examples) on stdout and exits 0, before anything else is checked; the first line of its synopsis is `install.sh [--version vX.Y.Z] [--scope user|project] [--cli-only | --plugin-only] [--replace-command]`. `--scope` takes `user` (the default) or `project`. A wrong argument (an unknown option, a missing or malformed value) prints the reason and the usage line on stderr and exits 2, before any command runs. Exit status is 0 when the install is done or nothing changed, 1 when a tool is missing (after the installer has named every missing tool it can find, with nothing installed), the command at `~/.local/bin/codeo` is not codeo's own, a download is refused or a step fails, and 2 for a usage error, including `--cli-only` with `--plugin-only` or with `--scope`, and `--replace-command` with `--plugin-only`.

Updating, replacing and restoring are in [Updating](updating.md#updating).

## What is downloaded and not verified

codeo downloads several things it does not check against a published fingerprint. This is what each one is, where it comes from and what, if anything, checks it.

| What | Where it comes from | What checks it |
| --- | --- | --- |
| The `apt` packages of the dev container | Ubuntu's archive, and `gh` from GitHub's `apt` repository, during the image build; in the C# + Angular example also Docker's and NodeSource's repositories, and the system libraries `playwright install --with-deps` adds | `apt` checks their signatures; the package versions are not pinned, so a rebuild can take newer ones (the example's Node floats within 22.x) |
| Playwright's Chromium and the npm packages `npx` fetches, in the C# + Angular example's image build | Playwright's download servers, and the npm registry | Not checked by codeo. `PLAYWRIGHT_VERSION` pins the `playwright` package, which fixes the Chromium build it downloads, but Playwright publishes no checksum for the browser archive and codeo records none; the npm packages `npx` fetches are not checked beyond the integrity data npm serves from the same registry |
| Claude Code and agy in a running container | Each tool's own update, run from the container | Nothing in codeo: both update themselves, so after the first update the binary is not the pinned one. The pinned binary is checksummed at build |
| Anything `claude install` or `agy install` fetches besides the binary, during the image build | The vendor's servers, from the `install` step of each tool | Nothing: the `claude` on `PATH` is checked against its recorded checksum after `claude install` runs, and the agy archive is checked before `agy install` runs and the installed `agy` binary on `PATH` is re-checked against the unpacked binary's SHA512 after `agy install` runs; anything else either installer fetches is not checked |
| The pinned checksums themselves | The vendor's manifest or listing (for the example, Microsoft's .NET release metadata and `dl.k8s.io`), read over TLS when an engineer ran `bash tools/pins.sh refresh` | Nothing beyond TLS: they stop a rebuild from changing, and do not show who published the bytes |
| `install.sh` | `raw.githubusercontent.com` at the release tag it resolves | Each file of the host command half is checked against the `SHA256SUMS` fetched from the same tag on the same host. That proves the files arrived intact; it does not prove who published them, because whoever can change a file there can change `SHA256SUMS` beside it. For releases v1.0.12 and later, a missing `SHA256SUMS` (HTTP 404) or any other failure to fetch it is a refusal (exit 1, nothing changed). With a token (`GH_TOKEN`, `GITHUB_TOKEN` or `gh auth token --hostname github.com`) the files come from the GitHub API instead (a token GitHub rejects with 401 or 403 is skipped for that file and the public URL is tried once). `superpowers` is pinned to a verified tag and commit SHA (`SUPERPOWERS_TAG` / `SUPERPOWERS_SHA`) |
| `codeo update` | `raw.githubusercontent.com` at the highest release tag (in codeo's own repository) or at the project's base branch (in any other project) | Each file is checked against the `SHA256SUMS` fetched from the same tag on the same host. That proves the files arrived intact; it does not prove who published them, because whoever can change a file there can change `SHA256SUMS` beside it. For releases v1.0.12 and later, a missing `SHA256SUMS` (HTTP 404), an unlisted `install.sh` during host plugin sync, or any other failure to fetch it is a refusal (an adopted project's base branch stays silent on 404, and so does a rejected token whose public retry finds no `SHA256SUMS` there). With `CODEO_RAW_URL` set, `SHA256SUMS` is not fetched or checked: one note says the downloads were not verified, and the update goes on |

What is pinned:

- The base image, by digest: `UBUNTU_DIGEST` holds the digest of the `26.04` tag's index, so one value serves `amd64` and `arm64`, and the first `FROM` line is `FROM ubuntu:26.04@${UBUNTU_DIGEST}`.
- The `gh` keyring, by fingerprint: `GH_APT_FINGERPRINTS` lists the primary-key fingerprints the keyring may hold; the build fetches the keyring, compares its fingerprints with the list, and trusts it only when they are equal.
- Claude Code, by version and checksum: `CLAUDE_VERSION` and one SHA256 per architecture (`CLAUDE_SHA256_AMD64`, `CLAUDE_SHA256_ARM64`).
- agy, by URL and checksum: one URL (`AGY_URL_AMD64`, `AGY_URL_ARM64`) and one SHA512 (`AGY_SHA512_AMD64`, `AGY_SHA512_ARM64`) per architecture.
- The .NET SDK in the C# + Angular example, by version and checksum: `DOTNET_SDK_VERSION` and one SHA512 per architecture (`DOTNET_SHA512_AMD64`, `DOTNET_SHA512_ARM64`), read from Microsoft's release metadata (`releases.json`). The Dockerfile fetches the archive, checks it and unpacks it; no installer script runs.
- `kubectl` in the example, by version and checksum: `KUBECTL_VERSION` and one SHA256 per architecture (`KUBECTL_SHA256_AMD64`, `KUBECTL_SHA256_ARM64`), read from `dl.k8s.io`.
- The NodeSource and Docker `apt` keys in the example, by fingerprint, as `gh`'s is: `NODESOURCE_APT_FINGERPRINTS` and `DOCKER_APT_FINGERPRINTS`. The build fetches each key, compares its fingerprints with the list and trusts it only when they are equal; `apt` then checks the packages' signatures, and the versions are not pinned.
- Playwright in the example, by package version: `PLAYWRIGHT_VERSION`, used as `npx --yes playwright@${PLAYWRIGHT_VERSION}`. This fixes the Chromium build, not the archive's bytes (see the table above).
- The sandbox image, by digest: `.sbx/claude-image` holds one line, `docker.io/sbx/claude@sha256:<64 hex digits>`, and `codeo-sandbox.sh` refuses any other line.
- The codeo plugin, by tag and commit SHA: `.codeo/config.json` pins `plugin.repo`, `plugin.ref` (`vN.N.N`), and required 40-character `plugin.sha` (verified against `origin/<base>` and the installed marketplace/clone `HEAD`).
- The third-party `obra/superpowers` plugin, by tag and commit SHA: `SUPERPOWERS_TAG` and `SUPERPOWERS_SHA` in `install.sh` and `.devcontainer/scripts/plugins.sh`, checked for agreement by `tools/pins.sh check`.
- GitHub Actions workflows: all shipped and repo workflows (`.github/workflows/*.yml`, `templates/workflows/*.yml`) pin `actions/checkout` to a 40-character commit SHA, checked by `tools/pins.sh check`.

The nine values are `ARG` lines in all three Dockerfiles (the template's, codeo's own and the example's), and the example's Dockerfile holds nine more in its toolchain section: the .NET SDK version and its two SHA512s, the NodeSource and Docker key fingerprints, the `kubectl` version and its two SHA256s, and the Playwright version. The example's toolchain runs neither `dotnet-install.sh` nor NodeSource's `setup_22.x`. The core Dockerfile runs neither vendor installer script: it downloads each pinned binary, checks it, installs it and, for Claude Code, checks the binary `claude install` put on `PATH`. When a digest, a fingerprint or a checksum differs from its pin, the build stops at the step that downloaded the value and prints an error naming it: a checksum mismatch from `sha256sum` or `sha512sum`, the `gh keyring: fingerprints are …` line, or a pull error for the base image.

```mermaid
flowchart TD
  A["FROM ubuntu:26.04@digest"] --> B["gh keyring: fetch, compare fingerprints, then trust"]
  B --> C["Claude Code: fetch binary, sha256sum -c"]
  C --> D["claude install, then sha256sum -c on the installed binary"]
  D --> E["agy: fetch archive, sha512sum -c, install"]
```

The example's toolchain section is built in five steps, and each stops the build on a mismatch except the Chromium download:

```mermaid
flowchart TD
  A[".NET: fetch tar.gz, sha512sum -c, unpack"] --> B["NodeSource key: compare fingerprints, then apt"]
  B --> C["Playwright: npx playwright@PINNED install, Chromium unchecked"]
  C --> D["Docker key: compare fingerprints, then apt"]
  D --> E["kubectl: fetch binary, sha256sum -c, install"]
```

A refresh at every release moves the pins: `bash tools/pins.sh refresh`, a step of [the release checklist](release-checklist.md), reads each value from its vendor and rewrites the three Dockerfiles; the example's nine are written to the example only. When GitHub rotates the `gh` key, or Docker or NodeSource rotates theirs, rebuilds fail until the next `bash tools/pins.sh refresh --accept-key`, which covers all three keys. A project's own Dockerfile is a seed file and keeps the pins it was written with, so after a key rotation its fingerprint (`GH_APT_FINGERPRINTS`, `NODESOURCE_APT_FINGERPRINTS` or `DOCKER_APT_FINGERPRINTS`) is copied from the template or the example by hand: `refresh --accept-key` rewrites codeo's own three files only. See [Container templates](container-templates.md#managed-and-seed-files).
