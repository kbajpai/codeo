# Installing

What codeo needs on your machine, the one command that installs it, and its options.

[README](../README.md)

## Requirements

- bash 4.3 or later
- `jq`
- `git`
- `gh`, the GitHub CLI; board use also needs `gh project`, which reads GraphQL, so the token must be allowed to use it
- `claude`, Claude Code

`install.sh` checks all five tools in one run and names every one that is missing or too old; `/codeo:doctor` checks bash, `jq` and `git`, its `gh-auth` check covers `gh`, and it never runs `claude`. The installer installs none of them: use your system's package manager, then run it again.

## Installing

One command installs codeo and the superpowers plugin it builds on, for you, in every project:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash
```

It installs the latest release, which is the highest `vX.Y.Z` tag of the repository. Claude Code sessions that are already open need a restart to load the plugins. It prints one `install:` line per step, between the lines `claude` prints itself.

<details>
<summary>What it prints</summary>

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

`install.sh` installs the two plugins and not the `codeo` host command, which opens the containers from a terminal and is installed separately, with its man page `codeo(1)`, and its bash and zsh shell completions; the [quick start](quickstart.md) walks through it from a bare host, and [Installing the `codeo` command](../.devcontainer/README.md#installing-the-codeo-command) has the details.

Run it again and nothing changes:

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

## Options

`--version` installs a release other than the latest (`v1.0.13`, or `1.0.13`). The installer checks the tag exists before it changes anything. Asking for a different version than the one installed replaces it; [docs/updating.md](updating.md) shows what that prints, including a downgrade:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --version v1.0.13
```

`--scope project` installs both plugins for one project instead of for you. Run it inside the project's git repository (any folder in it works); it writes the project's `.claude/settings.json`:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --scope project
```

<details>
<summary>What it prints</summary>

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
    "superpowers@superpowers-marketplace": true
  },
  "extraKnownMarketplaces": {
    "codeo": {
      "source": {
        "ref": "v1.0.14",
        "repo": "kbajpai/codeo",
        "source": "github"
      }
    },
    "superpowers-marketplace": {
      "source": {
        "repo": "obra/superpowers-marketplace",
        "source": "github"
      }
    }
  }
}
```

</details>

`ref` pins the codeo release the project uses; write the newest release tag, which `git ls-remote --tags --refs https://github.com/kbajpai/codeo 'v*'` lists. A teammate who opens the folder in Claude Code and trusts it is offered both plugins. A later run that replaces codeo on your machine drops this project's install (see [Updating](updating.md#updating)). To move the project to another release, change `ref` ([Moving a project's pin](updating.md#moving-a-projects-pin)).

`-h` or `--help` prints sectioned help (name, synopsis, description, options, exit status, environment and examples) on stdout and exits 0, before anything else is checked; the first line of its synopsis is `install.sh [--version vX.Y.Z] [--scope user|project]`. `--scope` takes `user` (the default) or `project`. A wrong argument (an unknown option, a missing or malformed value) prints the reason and the usage line on stderr and exits 2, before any command runs. A missing tool exits 1 after the installer has named every missing tool, and installs nothing.

Updating, replacing and restoring are in [Updating](updating.md#updating).

## What is downloaded and not verified

codeo downloads several things it does not check against a published fingerprint. This is what each one is, where it comes from and what, if anything, checks it.

| What | Where it comes from | What checks it |
| --- | --- | --- |
| The base image of the dev container | `FROM ubuntu:26.04` in `.devcontainer/Dockerfile`: a mutable tag, with no digest | Nothing in codeo; a rebuild takes whatever the tag points at that day |
| The `gh` apt key | `https://cli.github.com/packages/githubcli-archive-keyring.gpg`, fetched with `curl` during the image build | Nothing: the key is saved and trusted for the `gh` apt repository without a fingerprint check |
| The Claude installer | `https://claude.ai/install.sh`, run as `curl ... \| bash -s latest` during the image build | Nothing in codeo: the script is not pinned and it installs the `latest` release. The build runs `claude --version` afterwards, which fails the build only when nothing was installed |
| The Antigravity installer | `https://antigravity.google/cli/install.sh`, run as `curl ... \| bash` during the image build | The installer checks the SHA512 of the binary it downloads; the script itself is not pinned. The build runs `agy --version` afterwards |
| `codeo update` | `raw.githubusercontent.com` at the highest release tag (in codeo's own repository) or at the project's base branch (in any other project) | Each file is checked against the `SHA256SUMS` fetched from the same tag on the same host. That proves the files arrived intact; it does not prove who published them, because whoever can change a file there can change `SHA256SUMS` beside it. A `SHA256SUMS` that is missing (HTTP 404) is one note and the update goes on unverified; any other failure to fetch it is a refusal. With `CODEO_RAW_URL` set, `SHA256SUMS` is not fetched or checked: one note says the downloads were not verified, and the update goes on |

What is pinned:

- The sandbox image, by digest: `.sbx/claude-image` holds one line, `docker.io/sbx/claude@sha256:<64 hex digits>`, and `codeo-sandbox.sh` refuses any other line.
- The codeo plugin, by tag: `install.sh` adds the marketplace as `kbajpai/codeo@<tag>`, and a project's `ref` names the release it uses. A tag is a name a maintainer can move; it is not a content hash.

Pinning the rest is a separate piece of work. Each pin needs a step that refreshes it at every release (a new base image digest, a new key fingerprint, a version and checksum for each installer), and a pin nobody refreshes ages into a build that fails or a base that stops getting security fixes.
