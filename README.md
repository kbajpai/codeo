# codeo

codeo is an agent-workflow plugin for Claude Code. It is for engineers who work from GitHub issues: it carries a piece of work from issue to merged pull request through six steps (issue, init, plan, implement, QC and close), keeping a dossier of each step in the repository. It needs bash, `jq`, `git`, `gh` and `claude`, and a GitHub repository to work in. It is unrelated to SYSGO's CODEO IDE and to GoCodeo.

## Contents

- [Start here](#start-here)
- [Requirements](#requirements)
- [Installing](#installing)
- [Setting a project up](#setting-a-project-up)
- [Your first workflow](#your-first-workflow)
- [Configuration](#configuration)
- [Troubleshooting](#troubleshooting)
- [Updating](#updating)
- [Uninstalling](#uninstalling)
- [The skills](#the-skills)
- [More documentation](#more-documentation)
- [Contributing](#contributing)

## Start here

1. Run the one install command in [Installing](#installing) and watch it print an `install:` line for each step.
2. Restart Claude Code, so the new session lists the codeo commands.
3. In your project, run `/codeo:setup` and then `/codeo:doctor`, and see `.codeo/config.json` written and every check pass or each failure explained ([Setting a project up](#setting-a-project-up)).
4. File your first issue with `/codeo:issue` and see it created on GitHub.
5. Run the six steps for that issue, each handing off to the next ([Your first workflow](#your-first-workflow)).
6. Merge the pull request that `/codeo:close` opens, then run `/codeo:close` again, which proves the merge and finishes the workflow; a review send-back adds runs before that, and when you accept `/codeo:close`'s background watch (not offered when the lock's `host` is `web`; run `/codeo:close` again instead) the same session finishes without a second command.
7. If something stops, find its message in [Troubleshooting](#troubleshooting).

### Quick start for the host command

[Quick start](docs/quickstart.md) takes a machine with none of codeo's tools to a running `codeo home`. It installs the prerequisites, logs in, installs the plugins and the `codeo` command with its man page, and starts the home container. It then runs one issue from `codeo go` to `codeo done`.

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

`install.sh` installs the two plugins and not the `codeo` host command, which opens the containers from a terminal and is installed separately, with its man page `codeo(1)`; the [quick start](#quick-start-for-the-host-command) walks through it from a bare host, and [Installing the `codeo` command](.devcontainer/README.md#installing-the-codeo-command) has the details.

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

### Options

`--version` installs a release other than the latest (`v1.0.13`, or `1.0.13`). The installer checks the tag exists before it changes anything. Asking for a different version than the one installed replaces it; [docs/updating.md](docs/updating.md) shows what that prints, including a downgrade:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --version v1.0.13
```

`--scope project` installs both plugins for one project instead of for you. Run it inside the project's git repository (any folder in it works); it writes the project's `.claude/settings.json`:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --scope project
```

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

Commit the file it wrote. This is its content (`jq -S . .claude/settings.json`), and you can write it by hand instead:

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

`ref` pins the codeo release the project uses; write the newest release tag, which `git ls-remote --tags --refs https://github.com/kbajpai/codeo 'v*'` lists. A teammate who opens the folder in Claude Code and trusts it is offered both plugins. A later run that replaces codeo on your machine drops this project's install (see [Updating](#updating)). To move the project to another release, change `ref` ([Moving a project's pin](docs/updating.md#moving-a-projects-pin)).

`-h` or `--help` prints sectioned help (name, synopsis, description, options, exit status, environment and examples) on stdout and exits 0, before anything else is checked; the first line of its synopsis is `install.sh [--version vX.Y.Z] [--scope user|project]`. `--scope` takes `user` (the default) or `project`. A wrong argument (an unknown option, a missing or malformed value) prints the reason and the usage line on stderr and exits 2, before any command runs. A missing tool exits 1 after the installer has named every missing tool, and installs nothing.

Updating, replacing and restoring are in [Updating](#updating).

## Setting a project up

Run these once, in the project's git repository, inside Claude Code, after installing the plugin. Each skill runs a script, and the script's own output is what the skill reports.

### 1. Run /codeo:setup

It creates `.codeo/` with a starter `config.json` (the schema, the repository's owner and name read from the `origin` remote, the base branch read from `origin/HEAD`, and empty `suites` and `resources`), a `.codeo/.gitignore` for the per-checkout files, and `docs/plans/`. A value it cannot read is written as `TODO-set-me` and named on stderr. Until you replace it, `/codeo:doctor` fails `config` (`config.json: repo.owner is still TODO-set-me`, and likewise `repo.name` or `baseBranch`) and the checks that read the config cannot run: `plugin-pin`, `codename`, `config-keys`, `gh-scopes`, `board`, `suites` and, in a project with container scripts, `containers` report `skipped: config is unusable`, and so does `ruleset`, which reports `skipped: baseBranch is not set` instead only when `baseBranch` is itself `TODO-set-me` (a `baseBranch` key that is missing is `config is unusable`); `priority-labels` prints nothing, `schema` can still say `ok`, and `gh-auth`, `deps`, `overlays` and `superpowers` do not read the config. It refuses to overwrite a `config.json` that exists, unless `--containers` is the only option besides `--codename`: that runs on an existing config and adds a missing `codename` and `plugin` pin (see [Adopting codeo with containers](#adopting-codeo-with-containers)). `--stack <name>` records a stack name; `--codename <name>` records the project's codename (2-30 characters of lower-case letters, digits and single hyphens, starting with a letter); `--containers` also writes the dev container and sandbox files. In a project cloned from a GitHub repository whose `origin` points at it, `setup` prints:

```
codeo: created .codeo/config.json for kbajpai/codeo (base main); run /codeo:doctor next
```

That file reads:

```json
{
  "schema": 1,
  "repo": {
    "owner": "kbajpai",
    "name": "codeo"
  },
  "baseBranch": "main",
  "suites": [],
  "resources": []
}
```

### 2. Edit .codeo/config.json

Every key is in [Configuration](#configuration). The one thing most projects set first is `suites`, the build and test commands `/codeo:implement` and `/codeo:qc` run. A suite names itself and gives its commands:

```json
{
  "suites": [
    { "name": "app", "build": "npm run build", "test": "npm test" }
  ]
}
```

`board`, `models` and everything else optional are written by hand; setup does not write them. `/codeo:setup --codename <name>` also writes `codename`, `--containers` writes `codename` and the `plugin` pin, and `--stack <name>` writes `stacks`.

### 3. Run /codeo:doctor

It checks that everything the workflow needs is in place and reports every failure, not only the first. Fix what it reports (see [Troubleshooting](#troubleshooting)) and run it again until it ends clean. With a logged-in `gh` and superpowers installed it shows:

| Check | Status | Detail |
|---|---|---|
| config | ✅ | config.json is valid |
| schema | ✅ | supported (plugin understands up to 1) |
| plugin-pin | ✅ | not pinned |
| codename | ✅ | not set |
| config-keys | ✅ | every key is known |
| gh-auth | ✅ | gh api user succeeded |
| gh-scopes | ✅ | no board configured; the project scope is not needed |
| board | ✅ | no board configured |
| ruleset | ✅ | main requires: tests qc-verdict |
| suites | ✅ | 0 suite(s), every build and test command resolves |
| deps | ✅ | jq, git, bash 5.3.9(1)-release |
| overlays | ✅ | none |
| superpowers | ✅ | installed |

`bash scripts/doctor.sh` prints the same checks as plain `ok` and `fail` lines, and `bash scripts/doctor.sh --markdown` prints the table above, which is what `/codeo:doctor` passes. Both forms exit 1 when any check failed and 0 when none did. Any other argument prints `usage: doctor.sh [--markdown]` on stderr and exits 2.

That is what a project sees when its base branch has the ruleset. A new repository has no branch ruleset yet, so the `ruleset` row shows ❌ (`main does not require: tests qc-verdict`, or `could not read rules`) until the base branch requires the checks `tests` and `qc-verdict`, or you list your own under `ci.requiredChecks` (see [Configuration](#configuration)); see **ruleset.** in [Checks from /codeo:doctor](#checks-from-codeodoctor).

Two more checks print only in some projects: `priority-labels` when `issue.priority` is `true`, and `containers` when the project has container scripts (`.devcontainer/codeo-container.sh` or `.sbx/codeo-sandbox.sh`); see **priority-labels.** and **containers.** in [Checks from /codeo:doctor](#checks-from-codeodoctor).

Then commit `.codeo/` and `docs/plans/`; the config is shared by everyone who works on the project.

### Running on the host

The home role runs `/codeo:issue`, `/codeo:init`, `/codeo:triage` and `/codeo:cleanup` in a clone named `<codename>-home`. A project with its own role guard refuses a skill outside its checkout, and the plugin's edit guard refuses project edits in a home checkout (see [The edit guard](docs/home-checkout.md#the-edit-guard)). The project needs a GitHub repository whose `origin` remote points at it; a project board is optional.

On the host, `codeo go <N>` and `codeo done <N>` run from the home clone: `CODEO_HOME_CLONE`, else the current directory when its role is `home`; anywhere else they stop with `is not a codeo home checkout`. `codeo go` runs `/codeo:init #<N> --approved` headless through `claude -p`, so the issue starts without the review stop (see [Your first workflow](#your-first-workflow)); `codeo done` proves the issue finished before it removes the container.

See [docs/home-checkout.md](docs/home-checkout.md) for the home checkout, the guard and the tracking comment, and [.devcontainer/README.md](.devcontainer/README.md) for the dev container.

### Adopting codeo with containers

A project that wants codeo's dev container and sbx sandbox files has two ways to adopt them. Both need the same things first: the repository exists on GitHub, the clone's `origin` remote points at it, and `gh` is logged in with access to it. codeo never creates a repository. The one-command way checks all three and stops with `init: fail preflight` when one is missing.

Four more conditions decide whether the result works:

- **The repository is public.** The container route builds the image from `https://github.com/<owner>/<repo>.git`, clones the repository inside the container, and the `codeo` command, its scripts, its man page and the project's `codeo` install line (under *The project's `codeo` command* below) download from `raw.githubusercontent.com`. The image build's Git URL, the container's clone and the `raw.githubusercontent.com` downloads use no credentials (the `codeo issue` branch lookup uses the host's own `git`, which can use the host's credentials). For a private repository the install line, `codeo issue <N>`, `codeo go <N>`, `codeo update` and the container's clone fail with no explanation. The workarounds are narrow. `CODEO_CONTEXT` (the `.devcontainer` directory of a local clone) builds the image without fetching it, but the container still clones from `CODEO_REPO_URL` with no credentials, so a private repository's container still fails at the clone. `CODEO_RAW_URL` names another base URL the `codeo` command downloads `codeo`, its four scripts and its man page from, and a script already in `CODEO_HOME` is not downloaded again. The sandbox route's clone is made by the host's own `git`. codeo does not test a private repository and has no authenticated fetch. The wizard prints a note when `gh` reports the repository private; it is a note, not a refusal.
- **The home checkout's folder is named `<codename>-home`.** The clone you run `/codeo:setup --containers` or the wizard in is a home checkout only under that name. The role guard decides it (`.devcontainer/scripts/role.sh`): On the host, a clone is a home checkout when its folder is named `<codename>-home`, it holds no lock and it is on the base branch; a host clone with no lock in a differently named folder reads as `stray`, and the home skills (`/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`) are refused there. (A clone inside a container in a folder named neither `<codename>-home` nor `<codename>-<N>` is not guarded at all.) Both ways end by printing the name the folder needs and whether the current folder has it; rename or re-clone the folder when it does not.
- **The project's clone is not at `~/<codename>`.** The `codeo` command keeps its scripts and sandbox clones in `~/<codename>` (`CODEO_HOME`), and the codename defaults to the repository's name. When `CODEO_HOME` is unset and `~/<codename>` is a git checkout, the commands that keep files there (`home`, `issue`, `shell`, `list`, `default`, `update`, `go` and the sandbox forms of `open`, `rm` and `done`) stop with "is a git checkout; set CODEO_HOME". `help`, `--version` and a container's `rm` and `done` do not. Keep the project's clone elsewhere, or set `CODEO_HOME` to another directory.
- **One `codeo` command serves one project per machine.** The rendered `codeo` command is installed as `~/.local/bin/codeo`, the same name and path as codeo's own command and as every other adopted project's, and it carries its project's codename and repository. Installing a second project's command at that path replaces the first, and `codeo` on `PATH` is whichever project's command was installed last; `codeo issue 5` then works on that project's repository, `codeo go 5` starts its issue 5 and `codeo rm 5` removes that project's `<codename>-5`. To work with two projects, install each command under its own file name, for example `~/.local/bin/<codename>`; renaming the file is enough, because the command keeps its files in `~/<codename>` (a different directory for each codename) and `codeo update` replaces the file it runs as. The command's messages and the `codeo rm <N>` a workflow prints still say `codeo`: type the renamed command in its place.

In a command below, `<plugin>` is the installed plugin's directory. `bash .devcontainer/scripts/codeo-root.sh` run inside a project that has the container scripts prints it and exits 0, or exits 1 with one `codeo-root:` line when it finds no installed codeo (`CODEO_ROOT` overrides the lookup; one set to a directory without `scripts/lock.sh` fails). Otherwise it is the `installPath` recorded for `codeo@codeo` in the plugin registry, `~/.claude/plugins/installed_plugins.json` (an entry for another project is skipped; `CLAUDE_CONFIG_DIR` replaces `~/.claude`), a directory under `~/.claude/plugins/cache/` in a default install, and the command fails when that directory has no `scripts/lock.sh`.

**One command.** From inside the project's clone, run:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/scripts/codeo-init.sh | bash -s -- --env containers
```

The command fetches the newest release (the highest `vX.Y.Z` tag) and works from the first release that ships `scripts/codeo-init.sh`; a release without it ends `init: fail fetch: <tag> has no scripts/codeo-init.sh`, and until one ships it, run `bash <plugin>/scripts/codeo-init.sh --env containers` from a checkout of codeo or the installed plugin instead.

`scripts/codeo-init.sh` fetches its own release when it runs alone like this, installs the plugins, writes `.codeo/config.json`, writes the container files and then runs the `/codeo:doctor` checks. It asks a few questions (codename, scope, the environment, `none` or `containers`, unless `--env` is given, and whether to add a suite) only at a terminal, and only for what a flag did not answer; `--yes` takes every default. Its other flags are `--codename <name>`, `--scope user|project`, `--version vX.Y.Z`, `--suite <name>:<paths>:<build>:<test>` (repeatable; the build command cannot contain a colon, only the test command may) and `--skip-install`, which leaves the plugin install to you. Each step prints one line, `init: ok <step>`, `init: skip <step>` (nothing to do, for example a config that already exists and is kept) or `init: fail <step>: <reason>`, `init: note: <text>` (a note that is not a step and does not change the exit status), and the doctor's lines follow. The steps run in this order: `preflight` (the repository exists and `gh` can see it), `install`, `config`, `suite` (one per `--suite`), `config` again for the plugin pin the container installs, and `containers`. The exit status is 0 when every step and every doctor check passed, 1 otherwise and 2 for a usage error. Running it again is safe: the config is kept, apart from the suites, the plugin pin and a missing codename its flags add (a config without a codename gets the one given or derived), and a codename that differs from the config's is ignored with one `init: skip codename` line; the container files are written only where absent, and the `containers` line counts those written and those kept.

A repository with no commit yet has no `origin/HEAD`, and the wizard then prints `init: fail config: baseBranch is TODO-set-me (the clone has no origin/HEAD: …)` and `init: skip containers: baseBranch is not set` in place of the lines below; the first run has already written `.codeo/config.json` with `baseBranch` set to `TODO-set-me`, and a rerun keeps that config and stops with `init: fail config: config.json: baseBranch is TODO-set-me; set baseBranch in .codeo/config.json to the repository's base branch`. Set `baseBranch` in `.codeo/config.json` to the branch (for example `main`) and run the wizard again; the config is kept, so nothing else changes. To avoid the failure, push the first commit and run `git remote set-head origin <base>` before the first run.

The block below is the output of a run on a Linux host with `--yes --skip-install --env containers --codename shopdemo` and one `--suite` per suite (`api`, `web` and `k8s`), in a clone of a repository with one commit on `main` and `origin/HEAD` set, with `dotnet`, `npm` and `kubectl` on the host's `PATH` and the superpowers plugin installed (without them doctor prints `fail suites` and `fail superpowers` lines in place of the two `ok` lines), whose `.devcontainer/Dockerfile` was already in place (the example's), which is why `init: ok containers:` reports 24 written and 1 kept; a project with no Dockerfile yet gets all 25 written. `--skip-install` is why the install step prints `init: skip`, and `fail ruleset` is the expected failure on a new repository (see below). The block is that run's output up to the `containers` line and doctor's lines; the wizard also prints the `init: note:` lines described here, which are not in the block. It prints the notes after the `containers` line, before doctor's lines: when it kept a seed file, `init: note: kept files are yours and are not checked against the templates …` (the sentence ends by pointing at `docs/container-templates.md`, Managed and seed files), and, when the containers step ran and the config has a codename, `init: note: the home checkout is a clone whose folder is named <codename>-home; this folder is '<folder>'`, followed, only when the folder is named otherwise, by `init: note: rename or re-clone it as <codename>-home to run the home skills (/codeo:issue, /codeo:init, /codeo:triage, /codeo:cleanup) here`. When `gh` reports the repository private, a note follows the `preflight` line: `init: note: <owner>/<repo> is private; the container route and the codeo command fetch GitHub URLs without credentials and fail for a private repository …`. It is a note, not a refusal; the run goes on:

```
init: ok preflight: kbajpai/rodeo2 exists and gh can see it
init: skip install: --skip-install
init: ok config: .codeo/config.json written
init: ok suite: api
init: ok suite: web
init: ok suite: k8s
init: ok config: plugin pin v1.0.14 (the container installs it)
init: ok containers: 24 written, 1 kept
ok config: config.json is valid
ok schema: supported (plugin understands up to 1)
ok plugin-pin: this plugin is 1.0.14, as plugin.ref pins
ok codename: shopdemo
ok config-keys: every key is known
ok gh-auth: gh api user succeeded
ok gh-scopes: no board configured; the project scope is not needed
ok board: no board configured
fail ruleset: main does not require: tests qc-verdict
ok suites: 3 suite(s), every build and test command resolves
ok deps: jq, git, bash 5.3.9(1)-release
ok overlays: 11 section(s) in 8 file(s)
ok superpowers: installed
ok containers: managed scripts match the templates
```

**Inside Claude Code.** With the plugin installed, run `/codeo:setup --containers`; add `--codename <name>` to choose the codename. It writes `.codeo/config.json` as [step 1](#1-run-codeosetup) describes, then the container files. It also writes `codename` (the repository's name made to fit the codename rule, when `--codename` is not given) and the plugin pin `plugin.repo` and `plugin.ref` (the newest release of codeo), so the files and the config agree and the container installs codeo; with no release to find, it says so in one line and still writes the files. In a project that already has a config, `/codeo:setup --containers` alone (or with `--codename <name>`, when the config has no codename) adds a missing `codename` and a missing pin to it and writes the container files, and changes nothing else in the config.

Either way, the files written are the managed scripts and the seeds. The managed files are `.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo-host.sh`, `.devcontainer/codeo-track.sh`, `.sbx/codeo-sandbox.sh`, the man page `.devcontainer/codeo.1` and the scripts under `.devcontainer/scripts/`; `bash <plugin>/scripts/containers.sh --force` rewrites them and `/codeo:doctor` checks that they match. The seeds are yours to edit and are never overwritten: `.devcontainer/Dockerfile`, `.devcontainer/devcontainer.json`, `.sbx/claude-image` and one for each of the eight workflow skills in `.codeo/overlays/`. [docs/container-templates.md](docs/container-templates.md) lists each file, where its names come from and where your own toolchain goes. The sandbox uses Docker's pinned image and does not get the project's toolchain, which the dev container does (see [docs/container-templates.md](docs/container-templates.md)).

**The host record.** A container or sandbox cannot see the machine it runs on, so `codeo-host.sh` reads the host's facts and the launcher (`codeo home` or `codeo issue <N>` for a container, `codeo issue --sandbox` for a sandbox) writes them into `~/.codeo-host` inside the container or sandbox when it creates it. The file is outside the clone and the `/workspaces` volume, so it is never committed or pushed. It holds the host's machine name, user, OS and version, architecture, CPUs, memory (rounded to the nearest GiB, on macOS and Linux alike), container engine (and, for a sandbox, `sbx <version>`, such as `sbx v0.54.1`), LAN IP (the private address of the interface the default route uses; when the default route gives none, the Docker and libvirt bridge interfaces and the tunnel interfaces (names starting `tailscale`, `wg`, `tun`, `tap`, `utun` or `zt`) are skipped (`ip -o -4 addr`; without `ip`, `hostname -I` skips only the default Docker bridge, 172.17.*, and a pick in 172.16/12 reads `(from hostname -I, interface not known)`); IPv4 10/8, 172.16/12, 192.168/16, 100.64/10 and 169.254/16 count, and so do IPv6 fc00::/7 and fe80::/10 when a probe returns one (`hostname -I` can list them; `ip -o -4` and `ipconfig` give IPv4); a host whose address is public records `unknown: the host's address is public, so it is not recorded`, and a value that is not an address (first octet 0, 127 loopback, or 224-255 multicast and reserved; an IPv6 `::`, `::1` or `ff…`; a malformed one) reads `unknown: <tool> printed nothing usable`; under WSL2 the address and the memory are read inside the WSL VM, not on the Windows machine, and each reads `(WSL2 VM, <distro>)` after the value (the address reads `(WSL2 VM, <distro>)` unless `wslinfo --networking-mode` prints `mirrored`, where the address is the Windows machine's and reads plain; the memory caveat holds in both modes), while under WSL1 they are the Windows machine's and read plain, the OS line saying `(WSL1, <distro>)`; behind a VPN whose tunnel is the default route, the tunnel's address is recorded, and on Linux with `ip`, when the default route's interface name starts `tailscale`, `wg`, `tun`, `tap`, `utun` or `zt`, it reads `(on <iface>, a tunnel interface)`; on macOS, when the default route's interface is not read, the address of `en0` (else `en1`) is recorded and reads `(on en0, the default route was not read)`) and Wi-Fi name. The public IP is never read: `codeo-host.sh` calls no network service. A fact the host cannot supply reads `unknown: <reason>`, and a command that exits non-zero with output reads `unknown: <cmd> failed` (the Wi-Fi name and the engine are recorded only when the host reports them: on macOS the name comes from the Mac's Wi-Fi device and reads `unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)` when it is not given, and on Linux `unknown: neither iwgetid nor nmcli reported a network` says why a Wi-Fi name is missing when both tools are installed, and `unknown: nmcli reported no active Wi-Fi network` appears only when `iwgetid` is not installed and `nmcli` lists networks but none is active). The record is written once and never refreshed. A container that has none gets one the next time `codeo home` or `codeo shell` runs against it, marked `after_creation=yes` and shown by `/codeo:meta` under the heading `Host record, written after this container was created`, with a `Recorded by` row instead of `Created by`, with the image read by `docker inspect` (else `unknown: the image was not read from the container`) (`codeo issue <N>` stops at an existing container, so it writes none), and `--rebuild` of a container writes a normal one; a record a launcher wrote is never rewritten; a sandbox that has none gets one only from `codeo issue --sandbox`, and `shell` and `open` of a sandbox write nothing. A container VS Code starts runs nothing of codeo's on the host, so, when a launcher did not start it (`CODEO_CMD_MODE` unset) and it is not a sandbox (no `~/.codeo-sandbox` marker), its record is a placeholder that holds the capture time, with `container=` reading `unknown: not known inside the container (clone folder <name>)`, and every host fact reads `unknown`, with that reason; a container a launcher started that has no record gets none from the start script, and a launcher that later runs replaces the placeholder with the real record, late, from `codeo home` or `codeo shell`. `/codeo:meta` shows the record, in the home container, an issue container or a sandbox, with no lock needed. It is a snapshot of the host at creation (for a late record, when the record was written), so the host OS, the engine, the LAN IP and the Wi-Fi name are the facts most likely to have changed, and the table marks them with ⚠️. [.devcontainer/README.md](.devcontainer/README.md) shows how it is captured.

Commit `.devcontainer/`, `.sbx/` and `.codeo/` to your base branch: `codeo issue <N>` downloads its scripts from there.

**The project's `codeo` command.** Once the files are on the base branch, install the project's own command on each host that runs `codeo issue <N>`, with `<owner>/<repo>` the repository and `<base>` its base branch (`baseBranch` in the config, default `main`):

```bash
mkdir -p ~/.local/bin ~/.local/share/man/man1 && curl -fsSL -o ~/.local/bin/codeo https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo && chmod +x ~/.local/bin/codeo && curl -fsSL -o ~/.local/share/man/man1/codeo.1 https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo.1
```

The same line is in [.devcontainer/README.md](.devcontainer/README.md#using-this-in-another-project), next to the one-`codeo`-per-machine condition above.

On the host the command also starts and finishes an issue in one step. `codeo go <N>` starts issue N from the home clone and opens its container, and `codeo done <N>` proves the issue finished and removes its container with the safe `codeo rm`, never `--force`. `codeo go` needs `claude` and `jq` on the host; `codeo done` needs `jq` and does not run `claude`. Both need a home clone (`CODEO_HOME_CLONE`, else the current directory when its role is `home`), and on macOS they stop first on a locked login keychain. `codeo --version` prints the command's version, and `codeo update` refreshes the command, its four scripts and its man page, and prints each file it downloads and installs and the version change. `codeo --help` and `codeo help <command>` (also `codeo <command> --help`) print help in seven sections (NAME, SYNOPSIS, DESCRIPTION, OPTIONS, EXIT STATUS, ENVIRONMENT and EXAMPLES) and exit 0; a bad or missing argument or an unknown command prints a short usage on stderr, followed by a `Try 'codeo <command> --help' for more information.` line naming the command's own help (`Try 'codeo --help'` when the command has no help page of its own: an unknown command, none, or `help`), runs nothing and exits 2. `man codeo` opens the manual page the install line puts in `~/.local/share/man/man1`; when `man` does not find it, that directory has to be on `MANPATH`, as `docs/quickstart.md` shows and [.devcontainer/README.md](.devcontainer/README.md#installing-the-codeo-command) describes. [.devcontainer/README.md](.devcontainer/README.md#starting-and-finishing-an-issue-with-one-command) has the steps. The headless run behind `go` has the reach of an unrestricted `Bash` on the host; the section says what that means.

A new repository has no branch ruleset, so the `ruleset` row of `/codeo:doctor` shows ❌ until the base branch requires the checks `tests` and `qc-verdict` (or `ci.requiredChecks` lists your own). On a host that has the project's toolchain and the plugins installed, the `ruleset` row is the one failure a fresh adoption is expected to show; a host without them also shows the `deps`, `superpowers` or `suites` check.

## Your first workflow

A piece of work goes through six slash commands, one after the other. Each step owns one file under `.codeo/<N>/`, where `<N>` is the GitHub issue number. That file is the step's *dossier*: it records what the step decided, so the next step (and you, later) can read it. `/codeo:close` moves the folder to `.codeo/done/<N>/` and pushes it before it opens the pull request, so the archive is part of the pull request and lands on the base branch when the pull request merges.

The example is issue #143, which fixed leftovers from an earlier change. Its finished workflow is archived in this repository under `.codeo/done/143/`, so you can open the file each step wrote: [issue.md](.codeo/done/143/issue.md), [init.md](.codeo/done/143/init.md), [plan.md](.codeo/done/143/plan.md), [implement.md](.codeo/done/143/implement.md), [qc.md](.codeo/done/143/qc.md) and [close.md](.codeo/done/143/close.md). For the long detail of each skill, follow its link to [docs/skills.md](docs/skills.md).

```mermaid
flowchart LR
  I["/codeo:issue"] --> N["/codeo:init"]
  N --> P["/codeo:plan"]
  P --> M["/codeo:implement"]
  M --> Q["/codeo:qc"]
  Q -->|clear| C["/codeo:close"]
  Q -->|findings| M
  Q -->|plan is wrong| P
  C -->|review feedback or conflict| M
  C -->|"--stash, or PR closed unmerged"| S(["parked: back to Ready or Backlog"])
  C -->|merged| D(["archived in .codeo/done/N"])
```

### 1. /codeo:issue

- **Run:** `/codeo:issue <idea, bug, or problem to turn into an issue>`.
- **It asks:** numbered questions (the problem, what is out of scope, what done looks like, constraints) in a draft file, `.codeo/intake/new-<slug>.<login>/issue.md`. It shows you the finished draft in the conversation and files nothing on GitHub until you approve.
- **It writes:** `.codeo/intake/<N>/issue.md` on the project's `codeo/intake` branch only (the example: [issue.md](.codeo/done/143/issue.md)), and the GitHub issue itself. With a project board, the card goes to Backlog.
- **It commits:** `docs(codeo): issue dossier for #<N> — filed`.
- **Next:** `/codeo:init #<N>` when the issue is Ready (or the project has no board). Otherwise `/codeo:triage` first, then `/codeo:init #<N>`.

Details: [docs/skills.md#issue](docs/skills.md#issue).

### 2. /codeo:init

- **Run:** `/codeo:init <number> [--approved]`. The number can be `42`, `#42` or the issue's URL. `--approved` is your approval given in advance, which `codeo go` passes: the review gate is skipped only when nothing in `init.md` is open and no stop applies, and the run records `approved in advance by the command that started this run` under `## Notes`. A bare `--approved` still stops and asks for the issue.
- **It asks:** almost nothing. It stops for one review of `init.md` (approve, change or reject; `--approved` skips it when nothing else is open), and for an override if you are taking over someone else's claim. Its own question list normally reads `None.`
- **It checks who you are:** `github.sh user whoami` must name a person's GitHub account. It refuses when it cannot tell who you are (`CODEO_GITHUB_LOGIN` counts only in a hosted web session, where it is compared with the owner and the assignees like any login but cannot vouch for you) and when the account is a bot or an organization, and it records you as the owner in `init.md`. When it cannot add you to the issue's assignees it records an `assignee-add failed` line under `## Notes` and says so. Every later step then checks you are that owner (see Troubleshooting, "A lock that is stuck or not yours").
- **It writes:** [.codeo/<N>/init.md](.codeo/done/143/init.md): the issue, the branch, the state, and the acceptance criteria word for word. It also copies the approved draft to `.codeo/<N>/issue.md`. Before it derives a branch name it asks origin whether the issue is already claimed (`codeo-claim/<N>`), so retitling an issue never starts a second workflow on it. It cuts the branch (`<type>/<N>-<slug>`) and pushes it together with the issue's claim ref `codeo-claim/<N>` in one atomic push: of two `init`s on one issue exactly one succeeds, and the other is told who holds it. It then moves the card to In progress (only from Ready, so a card someone moved meanwhile is left alone) and takes the workflow lock. The assignees are re-read before the claim push and you are added to them after it. `/codeo:close` releases the claim ref after the merge or an abandon; a stash keeps it. A failed assignment is recorded as an `assignee-add failed` line under `## Notes` of `init.md`, in a commit of its own that is pushed, and reported in the closing message; the claim stands on the pushed branch. Init stops before any of this when it cannot tell who you are.
- **It names leases:** it reads `intake.sh lease list --tsv` and prints `#<M> holds <resource>` for each lease another issue holds and `#<M> waits for <resource>` for each lease another issue waits for, and nothing when there are none. This issue's own rows are left out. It asks nothing and blocks nothing; a failed read is reported in one line, and the overlap is decided at `/codeo:plan`. `init` only prints these lines; it writes them into `init.md` in no mode. A successful `codeo go` prints only `container:` and `branch:` on stdout (`codeo issue`'s own output goes to stderr), so the engineer does not see them.
- **It commits:** `docs(codeo): init dossier for #<N>`, and a second commit, `docs(codeo): init dossier for #<N> — assignee-add failed`, only when the assignment failed.
- **Next:** `/codeo:plan`, usually in the same session.

Details: [docs/skills.md#init](docs/skills.md#init).

### 3. /codeo:plan

- **Run:** `/codeo:plan [optional: which part of the locked issue to plan]`.
- **It asks:** its questions go in the dossier, `.codeo/<N>/plan.md`, each with why it matters and the options. The run stops until you answer there; run the command again to continue. You then review the plan in the conversation.
- **It writes:** [.codeo/<N>/plan.md](.codeo/done/143/plan.md), the decisions. The plan itself goes under `docs/plans/` only after you approve it, and is left uncommitted for you to review. The output can also be a reference doc under `docs/`, or both. While you review it, the draft is a preview file, `.codeo/<N>/plan-draft.md`, which is not committed and is deleted once the real file is written. It never writes application code.
- **It compares:** the plan's footprint with every other workflow in flight. Each overlap becomes a numbered question in `plan.md`, and the run stops until you answer it. Every answer is written to the footprint's `sequenced:` line as `after #M — <why> (Q<k>)`, `beside #M — <what overlaps> (Q<k>)`, `rescoped — <what was dropped> because of #M (Q<k>)` or `locked — <resource> behind #M (Q<k>)`, and `none` only when no overlap was raised. For an exclusive resource it takes the resource's lease at the hand-off and, when another workflow holds it, the refusal names the holder, the wait is recorded and the run stops until the lease is free. A plan whose files fall under a parameterised resource such as `skill` (see [Configuration](#configuration)) writes `exclusive: skill:<dir>`, one lease per skill directory, so two plans for different skills run side by side and two for the same skill queue. The footprint block is described in [docs/dossier.md](docs/dossier.md#the-footprint).
- **It commits:** only the dossier: `docs(codeo): plan dossier for #<N>`, or with a suffix such as `— Q1-Q9 raised` or `— footprint`.
- **Next:** review and commit the plan, then `/codeo:implement`.

Details: [docs/skills.md#plan](docs/skills.md#plan).

### 4. /codeo:implement

- **Run:** `/codeo:implement [optional: plan path or slug]`. With no argument it uses the plan `plan.md` names.
- **It asks:** in the dossier, `.codeo/<N>/implement.md`, when the plan looks wrong or unclear or when another workflow overlaps this one (`overlap.sh`); and in the conversation when the plan is uncommitted or only staged, where it offers to commit it. A design question goes back to `/codeo:plan`.
- **It writes:** [.codeo/<N>/implement.md](.codeo/done/143/implement.md), with an `## Outcome` of what was built, the documentation pages changed, the build result and any deviations from the plan. The code is built task by task through the plan's superpowers skill. It builds each configured suite but does not run its tests.
- **It commits:** a round starts by merging `origin/<base>` into the branch (`sync-main.sh`; a merge commit when the base branch has moved, nothing when the branch already contains it), then one commit per task, then `docs(codeo): implement dossier for #<N>`.
- **Next:** `/codeo:qc`.

Details: [docs/skills.md#implement](docs/skills.md#implement).

### 5. /codeo:qc

- **Run:** `/codeo:qc`. It checks the workflow that holds the lock.
- **It asks:** nothing in the conversation, unless a question must be answered in the dossier, `.codeo/<N>/qc.md`; overlap with another workflow (`overlap.sh`) is one such question. It fixes nothing.
- **It writes:** [.codeo/<N>/qc.md](.codeo/done/143/qc.md): one `### Round` per pass, a table of the acceptance criteria, findings marked blocking or not, and a bold verdict with where to go next.
- **It commits:** a round starts by merging `origin/<base>` into the branch (`sync-main.sh --abort-on-conflict`; a merge commit when the base branch has moved, and a conflict aborts the merge and sends the branch back to `/codeo:implement`). After a clean sync the round records the base it graded as `Graded base: <sha>` (the base commit the graded tree contains, found with `git merge-base HEAD origin/<base>`) and, when the sync merged commits, `Behind: merged <n> commit(s) from origin/<base> before grading`. Then `docs(codeo): qc dossier for #<N>` (`— round <n>` for a later pass).
- **Next:** `/codeo:close` when the verdict is clear. Otherwise `/codeo:implement` or `/codeo:plan`.

Details: [docs/skills.md#qc](docs/skills.md#qc).

### 6. /codeo:close

- **Run:** `/codeo:close [--stash]`. `--stash` parks the workflow instead of finishing it.
- **It asks:** whether to delete the remote branch, once, after the merge. It never merges: you merge the pull request on GitHub, then run the command again. Overlap with another workflow (`overlap.sh`) is a numbered question in `close.md`, and so is what to do with a pull request closed unmerged: reopen it, stash the work or abandon it.
- **It writes:** [.codeo/<N>/close.md](.codeo/done/143/close.md). It archives the dossier to `.codeo/done/<N>/` and pushes it before opening the pull request, so the first check passes. The move into `.codeo/done/<N>/`, and back out on a send-back or a stash, goes through `scripts/archive.sh`, which changes nothing and refuses when the source is missing or not tracked or the destination already exists; `/codeo:close` stops on its one `archive: …` line (see Troubleshooting, "An `archive:` line from `/codeo:close`"). It then opens the pull request and records it. With a board, the card goes to In review when the pull request opens, back to In progress on a send-back, and to Done once the merge is proved and the issue is closed. On every pass of its waiting phase, after the pull, whether or not the pull request is behind the base branch, it first runs `scripts/base-moved.sh <N>`: when the base changed files QC graded, it sends the branch back to `/codeo:implement` as a `### Round <n> — base moved` round in `close.md` (the paths, `qc round at review: <k>`, the dossier un-archived, the card back to In progress); `/codeo:implement` merges the base and re-checks the named files, and `/codeo:qc` grades the merged tree and records a new `Graded base:`. The check also holds when the branch already holds the base through an *Update branch* merge. Exit 4 from the script says the QC round predates `Graded base:`. Any path both sides changed counts as moved, so a pull request that merges first can send a later one back through a round whenever they share a changed path. When the base changed nothing QC graded, or on exit 4, and the branch is behind the base branch (which GitHub reports only where the base requires branches to be up to date) with a clean `git merge-tree`, a clean `git merge --no-edit origin/<base>` is pushed for you. A conflict is a send-back. It comments on the pull request when it returns from review, listing what changed, and again after the merge, recording what it checked and released. After you merge and run it again, it proves the merge, releases every lease, asks about deleting the branch, then deletes the caller's own `codeo-live/<issue>/<login>/*` branches on origin (and an older-layout branch naming the caller; another login's stays for that login or for `/codeo:cleanup`) and releases the issue's `codeo-claim/<N>` branch with `claim.sh --release` on a merge and an abandon, never on a stash (a hosted web session deletes none: it cannot delete a branch, and the closing message names the command to run), and removes the lock. A stash sends the card back to Ready. A stash or an abandon removes you from the issue's assignees. A pull request closed unmerged can be abandoned, which sends the card to Backlog.
- **It commits:** `docs(codeo): close dossier for #<N> — archived`, then `docs(codeo): close dossier for #<N> — PR #<pr>`. Review feedback, a conflict with the base branch or a moved base is another round (`— review feedback`, `— conflicts with <base>`, `— base moved`) and goes back through `/codeo:implement` and `/codeo:qc`.
- **Next:** the first run ends by telling you to review and merge the pull request, then run `/codeo:close` again. After the merge, `/codeo:triage`, which looks for loose ends the work left behind. A stash ends with `/codeo:init #<N>`, to start it again.

Details: [docs/skills.md#close](docs/skills.md#close).

**Where each step runs.** `/codeo:issue` and `/codeo:init` run in a home checkout when the project has a role guard. `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` run in the issue's own checkout, the one that holds the lock. A project with no role guard, such as one just set up with `/codeo:setup`, has no such split: `/codeo:init` switches this checkout to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session. See [docs/home-checkout.md](docs/home-checkout.md).

**The closing block, and running a step again.** Every step ends with the same three-part block, so you never have to work out what to type next:

```
---
**Done:** <what this run did, in plain words>
**Next goal:** <the one outcome to reach next, and the skill that gets there>
**Steps:**
1. <the exact command to run first>
2. <the action after it>
```

Run the command in Steps 1. A step that was interrupted can be run again: it works out where the workflow stands from its dossier and from GitHub, and carries on. If it does not, see [Troubleshooting](#troubleshooting).

## Configuration

The project's settings live in `.codeo/config.json`. It is committed, so everyone on the project shares it. Four keys are required (`schema`, `repo.owner`, `repo.name`, `baseBranch`); every other key is optional and has the default shown. The plugin ignores a key it does not know, so a misspelt key does nothing, but `/codeo:doctor` fails it in its `config-keys` check. A dotted name in the table is a nesting path, written as nested objects (`plugin.ref` is `{"plugin": {"ref": ...}}`); `doctor` fails a flat key that contains a dot. The four required keys fail validation if they are missing or still hold the `TODO-set-me` marker that `/codeo:setup` writes for a value it could not read. `/codeo:doctor` checks that, and then `schema`, `plugin-pin`, `codename`, `config-keys`, `board` (`board.owner` and `board.projects` are read, and the board counts as set if either is present), `issue.priority`, `ci.requiredChecks` (against the base branch's ruleset, which also reads `repo.*` and `baseBranch`) and each suite's `build` and `test`. It does not check `resources`, `environment`, `hooks`, `modules`, `models`, `triage`, `invariants`, `docsDir`, `plansDir`, `labelTypes`, `skipGlobs` or `stacks`. `plugin-pin` reads `plugin.ref` in every project; that `plugin.repo` and `plugin.ref` are both set is checked only for a project that has container scripts (the `containers` check). `/codeo:setup` writes only the required keys plus an empty `suites` and an empty `resources`; `/codeo:setup --stack <name>` also writes `stacks`.

The table runs in five groups, in this order: required keys, project and suites, board and issues, environment and leases, models and checks. A key written `suites[].name` is a field of each entry in the `suites` list.

| Key | Required? | Default | What it does |
|---|---|---|---|
| `schema` | yes | none | The config format version, an integer. It is `1` today; a number higher than the plugin understands is refused. |
| `repo.owner` | yes | none | The GitHub owner of the repository. |
| `repo.name` | yes | none | The GitHub name of the repository. |
| `baseBranch` | yes | none | The branch workflows start from and pull requests target, such as `main`. |
| `codename` | no | none for `scripts/containers.sh`, which refuses a config without one; the dev container's `container-name.sh` and `role.sh` fall back to the clone's folder name. `/codeo:setup --containers` and `scripts/codeo-init.sh` write it (the repository's name made to fit the rule, unless you pass `--codename`) | A short name for the project, used to name its clones and dev containers (`<codename>-home`, `<codename>-<N>`). Lower-case letters, digits and single hyphens, starting with a letter. `/codeo:setup --codename` and `/codeo:doctor` require 2 to 30 characters; `scripts/containers.sh` and `/codeo:setup --containers` require the same, and refuse a config whose codename breaks it before they write anything. After you change the codename, run `bash <plugin>/scripts/containers.sh --force` to rewrite the managed scripts, and delete the seeds that carry the name (`.devcontainer/devcontainer.json` and the overlays `.codeo/overlays/init.md`, `cleanup.md` and `close.md`; the other overlays hold no codename and are left alone) before that run so it writes them again, or edit the old name in them by hand: a seed is never overwritten. Rename the home clone's folder to `<newname>-home` as well: under the old folder name the role check reads a host clone with no lock as `stray` and refuses the home skills there. Existing `<old>-N` containers and volumes keep the old name. |
| `plugin.repo` | no | none | The codeo plugin repository the dev container installs, as `owner/name`. Set it together with `plugin.ref`. |
| `plugin.ref` | no | none | The tag or branch of the codeo plugin the dev container installs. Needed together with `plugin.repo`. |
| `suites[].name` | yes, per suite | none | The suite's name. |
| `suites[].paths` | no | none (never matches) | Globs of the files that make this suite run; `*` stays within a folder, `**` crosses folders. A suite without `paths` never matches a path itself, but every suite runs when a changed path matches no suite. |
| `suites[].build` | no, but `/codeo:doctor` fails a suite without one | none | The command `/codeo:implement` and `/codeo:qc` run to build. `/codeo:doctor` fails a suite whose `build` is empty or unset, or whose first word is not found. |
| `suites[].test` | no, but `/codeo:doctor` fails a suite without one | none | The command `/codeo:qc` runs to test. `/codeo:doctor` fails a suite whose `test` is empty or unset, or whose first word is not found. |
| `suites[].filter` | no | none (the whole `test` command is the proof) | A command that runs one test; `{}` stands for the test's name. |
| `suites[].parallel` | no | `false` | `true` lets the suite run at the same time as other parallel suites. |
| `skipGlobs` | no | none | Globs of changed files to ignore when deciding which suites run. |
| `docsDir` | no | `docs` | The project's documentation folder. |
| `plansDir` | no | `docs/plans` | Where `/codeo:plan` saves plans. |
| `invariants` | no | none | The path of the project's invariants document. `/codeo:plan` reads it and `/codeo:qc` checks the change against it. |
| `modules` | no | none | Optional modules to switch on. Only `wiki` means anything; other entries are ignored. |
| `labelTypes` | no | `enhancement:feat`, `bug:fix`, `documentation:docs`; any other label gives `chore` | Maps an issue label to the type that starts its branch name. A `labelTypes` you write replaces the defaults whole. |
| `stacks` | no | none | Written by `/codeo:setup --stack`; read by nothing. It only records the stack names. |
| `board.owner` | yes, when `board` is set | none | The owner of the GitHub Projects board. |
| `board.gateProject` | yes, when `board` is set | none | The board's project number. `/codeo:init` starts only an issue whose card is in its Ready column. |
| `board.projects` | no | just `board.gateProject` | Every project number whose cards move as a workflow advances. |
| `board.statuses.backlog` | no | `Backlog` | The name of the board column for backlog. |
| `board.statuses.ready` | no | `Ready` | The name of the column for issues that may be started. |
| `board.statuses.inProgress` | no | `In progress` | The name of the column for issues being worked on. |
| `board.statuses.inReview` | no | `In review` | The name of the column for issues with a pull request open. |
| `board.statuses.done` | no | `Done` | The name of the column for finished issues. |
| `issue.priority` | no | off (only `true` turns it on) | `/codeo:issue` assigns one priority label (`priority: blocker`, `priority: high`, `priority: medium` or `priority: low`); `/codeo:doctor` checks the four labels exist. |
| `triage.parkedDays` | no | `7` | Days without a pushed change after which `/codeo:triage` asks about a workflow in flight as parked. |
| `resources[].name` | yes, per resource | none | The name of an exclusive resource, a lease two workflows cannot hold at once. |
| `resources[].paths` | no | none | Globs of the files that need the resource. `/codeo:plan` uses them to fill the `exclusive:` line of a plan's footprint, for every resource except the one named by `environment.resource`; for that one they only decide the `deploy=` line `scope.sh` prints, which says whether a change must be deployed. With no suites configured `scope.sh` prints no `deploy=` line, and `/codeo:implement` and `/codeo:qc` read the diff themselves. |
| `resources[].parameterised` | no | `false` | `true` makes the resource stand for `<name>:<suffix>` leases, never the bare name. The suffix is the path segment the first wildcard of the matching glob stands for. For example `{"name": "skill", "paths": ["skills/**", "tests/*-skill.test.sh"], "parameterised": true}` makes a plan that changes `skills/plan/SKILL.md` lease `skill:plan` and one that changes `skills/qc/SKILL.md` lease `skill:qc`, so the two run side by side. |
| `environment.resource` | no | none (no shared environment) | The resource that is the project's shared environment. `/codeo:implement` takes its lease at the first task that needs it; `/codeo:qc` releases it at a clear verdict, otherwise `/codeo:close` does. The `environment.hooks.*` commands run only for this resource. |
| `environment.hooks.start` | no | skipped | A command run first when the environment lease is taken; a non-zero exit refuses the lease. The hooks can run more than once: when its holder takes the lease again, which `/codeo:qc` does when `deployed` fails for want of activation, it re-runs `start`, `preflight` and `activate`, and `/codeo:qc` runs `start` when `deployed` reports a stopped workload, so each must be safe to run twice. |
| `environment.hooks.preflight` | no | skipped | Run after `start`; a non-zero exit refuses the lease. |
| `environment.hooks.activate` | no | skipped | Run after `preflight`; a non-zero exit refuses the lease. |
| `environment.hooks.revoke` | no | skipped | Run when the lease is released or a take fails; a failure is ignored. |
| `environment.hooks.deploy` | no | none (`/codeo:implement` stops if a plan needs a deploy) | The project's deploy command; its last line of output is the deployed revision. |
| `environment.hooks.deployed` | no | none | A command that prints one tab-separated row per workload (name, revision, state, and optionally declared yes or no), for `/codeo:qc` to check. |
| `hooks.onLeaseChange` | no | none | A command run, without failing the workflow, after every lease change that reaches origin. Top-level `hooks`, not under `environment`. |
| `models.subagent` | no | `sonnet` | The model every subagent of a workflow runs on; a hook refuses any other while a workflow is active. |
| `models.reviewer` | no | `opus` | The model of the `/codeo:qc` code reviewer, the one subagent allowed to differ. |
| `ci.requiredChecks` | no | `tests` and `qc-verdict` | The status checks the base branch's ruleset must require; `/codeo:doctor` checks them. |

The file `/codeo:setup` writes needs only the required keys:

```json
{
  "schema": 1,
  "repo": { "owner": "acme", "name": "shop" },
  "baseBranch": "main",
  "suites": [],
  "resources": []
}
```

A fuller file adds a codename, a shell suite, a board, priorities and models:

```json
{
  "schema": 1,
  "codename": "shop",
  "repo": { "owner": "acme", "name": "shop" },
  "baseBranch": "main",
  "suites": [
    {
      "name": "shell",
      "paths": ["scripts/**", "tests/**"],
      "build": "bash -n scripts/*.sh",
      "test": "bash tests/run.sh"
    }
  ],
  "resources": [],
  "board": { "owner": "acme", "gateProject": 3 },
  "issue": { "priority": true },
  "models": { "subagent": "sonnet", "reviewer": "opus" }
}
```

## Troubleshooting

The entries are in three groups. *During a workflow* covers what stops a step while you work an issue: a refused skill, a lock that is not yours, a step that stopped half way, and a card that is not Ready. *Checks from /codeo:doctor* covers the lines `/codeo:doctor` prints when codeo is not ready in a project. *Installing and the pin* covers two problems with `claude plugin` and `install.sh` that `/codeo:doctor` does not check. Each entry gives the symptom, the cause and the fix.

### During a workflow

**A role-guard refusal.** The skill guard is the project's own: it is this project's role check, run at the start of each skill. A plain `/codeo:setup` project has none, and `/codeo:setup --containers` installs `.devcontainer/scripts/role.sh` and the role-guard overlays, so such a project can be refused. If you meet a refusal, you are in a project that has added the guard; [docs/home-checkout.md](docs/home-checkout.md) and [.devcontainer/README.md](.devcontainer/README.md#roles-and-the-guard) describe it. To add a guard to your own project, see [Adopting the guard in your project](docs/home-checkout.md#adopting-the-guard-in-your-project).

- **Symptom.** The skill stops with one line that starts `/codeo:<skill> can't run here:` or says where the skill runs. For `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` in a container locked for another issue it reads `/codeo:<skill> runs in issue #<N>'s container, but this checkout's role is mismatch:<N>:<folder> (issue #<N>).`; for the home skills (`/codeo:issue`, `/codeo:init`, `/codeo:triage` and `/codeo:cleanup`) it names `a home checkout (the host clone named <codename>-home, or the home container)` in place of `issue #<N>'s container`.
- **Cause.** The skill belongs in another checkout. `/codeo:issue`, `/codeo:init`, `/codeo:triage` and `/codeo:cleanup` run in a home checkout; `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` run in the issue's own checkout.
- **Fix.** Run the skill in the checkout the line names. Nothing you say in the session lifts a refusal. In a dev container, a line with `role stale:<N>` says what became of the workflow: finished (`/codeo:cleanup` in a home checkout prints how to remove the container and, once you say you removed it, records that so the next run does not list the issue again unless it fails a proof, in which case it is still listed), stashed (`/codeo:init #<N>` in a home checkout is the way back, never the start script, and the old container is removed on the host first) or abandoned (nothing more runs there; check the branch is still on origin before removing the container). A workflow that is live but lost its lock is fixed by re-running `bash .devcontainer/scripts/devcontainer-start.sh`. The `stale` row of [.devcontainer/README.md](.devcontainer/README.md#roles-and-the-guard) has the full list. A clone named `<codename>-home` that reads as `stray` needs `jq` installed; see [docs/home-checkout.md](docs/home-checkout.md).

```
/codeo:plan runs in an issue's checkout, but this checkout's role is home.
```

The plugin also ships an edit guard, `hooks/home-guard.sh` (registered in `hooks/hooks.json`), which acts in the session's project (and its worktrees) when that project has `.devcontainer/scripts/role.sh`, and allows the call when it cannot find out the role. In a checkout whose role is `home`, `stale:?` or `stray`, Edit, Write, NotebookEdit and git writes through Bash are refused with one line, among them `commit`, `push`, `merge`, `rebase`, `cherry-pick`, `revert`, `am`, `apply`, `reset`, `stash`, `tag`, `add`, `rm`, `mv`, `restore`, `checkout -b`, `-B` or `--orphan`, and `switch -c`, `-C`, `--create`, `--force-create` or `--orphan` (the full list is in [The edit guard](docs/home-checkout.md#the-edit-guard)). The way out is `/codeo:issue`, then `codeo issue <N>`, then the work in that issue's checkout. The `.codeo/` exemption covers Edit, Write and NotebookEdit of a path under `.codeo/`, `git add`, `rm`, `mv` and `restore` when every pathspec is `.codeo` or under it, and `git commit` without `--amend`, `--only`, `--include` or `--` when everything it would commit is under `.codeo/`; any other path or git write is refused. Starting Claude Code with `CODEO_HOME_EDITS=allow` in the environment switches the guard off for that session (only the exact value `allow` counts); see [The edit guard](docs/home-checkout.md#the-edit-guard).

**A finished issue that `codeo done` will not remove.** This applies to a project with containers.

- **Symptom.** `codeo done <N>` prints `done: #<N> is not finished: <proof> failed; nothing removed`.
- **Cause.** The command proves the issue finished before it removes anything, and `<proof>` names the first proof that failed: `issue` (the issue is not closed), `pull-request` (no merged pull request, or no `.codeo/done/<N>` on the base branch), `branch` (the branch is still on origin), `dossier` (a dossier is still on a branch) or `lease` (the issue still holds a lease).
- **Fix.** Finish what the proof names (merge the pull request, delete the branch, release the lease) and run `codeo done <N>` again. `/codeo:cleanup` lists the same proofs for every finished issue; it stops with `the overlay's <key>: keeps a placeholder the script does not expand: {word}` when the overlay's `command:` or `fallback:` uses a `{word}` placeholder the script cannot fill, and the fix is the overlay.

**A codeo older than the one that last worked the issue.**

- **Symptom.** A step stops with `codeo: #<N> was last written by codeo <X>, this is codeo <Y>; update this codeo to <X> or newer (docs/updating.md)`, or, for a stamp that is not `X.Y.Z`, `codeo: #<N> has a codeo version stamp this codeo cannot read (<stamp>); update this codeo (docs/updating.md)`. `--override` does not lift either.
- **Cause.** The lock (its `codeo:` line) or the issue's dossier (the `cost: codeo <version>` of the bullets under `## Log` in each file of `.codeo/<N>/`, outside code fences) carries the version of a newer codeo, written by a teammate's session. Nothing else in a dossier counts as a stamp. This codeo may read what that one wrote wrongly, so it does not act on it. A stamp that is not `X.Y.Z` cannot be compared, so the second line names it, and updating does not lift it: correct the stamp in the lock (`.codeo/active`) or in the `## Log` line the refusal's `<stamp>` came from.
- **Fix.** Update codeo to `<X>` or newer, as in [Version skew](docs/updating.md#version-skew), restart every open Claude Code session, and run the step again.

**A lock that is stuck or not yours.** Every step after `/codeo:init` checks the workflow lock file first. The file belongs to one checkout (it is not committed), and `/codeo:close` removes it when the workflow ends, is stashed or is abandoned (the dev container start script also removes an empty one).

- **Symptom.** A skill stops and says there is no lock; or says the lock's `branch` differs from the branch you are on; or says the lock names a different issue from the one you asked for; or `/codeo:init` refuses because a lock already exists; or a `lock: TODO …` line appears.
- **Cause.** No lock means the step before was skipped, or you are in another checkout. A branch mismatch means someone switched branches or the lock is stale. The other two mean this checkout already holds a workflow. A `lock: TODO …` line means the lock script could not finish part of its work, and the line says which.
- **Fix.** For no lock, run `/codeo:init #<N>`. For a branch mismatch, switch back to the branch the lock names (`git switch <branch>`), or finish the workflow there with `/codeo:close` or `/codeo:close --stash`; do not edit `.codeo/active` to make it agree with the branch. For another issue, finish or stash that one first, in its own checkout. When `/codeo:init` refuses, run it in another checkout (a second clone or a `git worktree`), or finish this workflow with `/codeo:close`. For a `lock: TODO …` line, do what it says, except as set out here: the example below is the one case where you edit the lock, by writing the volume name into its `volume:` line (`docker volume ls` on the host lists the volumes). For a TODO that says no single `init.md` names the branch and found 0, run `/codeo:init #<N>`. For a TODO that says the issue is stashed or abandoned, `/codeo:init #<N>` resumes a stashed issue; for an abandoned one it stops with the `claim: #<N> was abandoned …` line, and there are two ways on: say in so many words that you are taking the work up again, or delete the old branch on origin and run `/codeo:init #<N>` again (the card must then be Ready; see "A card that is not Ready" below). When the TODO says it found more than one, more than one `init.md` names the branch (several live dossiers or, when none is live, several archived under `.codeo/done/` that the base branch does not have yet); despite the line's "run init for the issue", `/codeo:init` does not fix it: settle by hand which issue owns the branch, then re-run the script. For a TODO that says the local branch holds commits the branch it would check out lacks (`origin/<branch>` or the current `HEAD`), or that the branch `HEAD` is on and `origin/<branch>` have diverged, reconcile by hand (the `git log --oneline …` command the line prints shows the commits) and re-run the script; `/codeo:init` does not fix it. Taking a lock that exists only prints `lock already taken`.

A step that stops on the lock prints one of three `codeo:` lines: `codeo: #<N> belongs to <owner> (claimed) — you are <login>; …` (`(last resumed <date>)` after a resume), `codeo: #<N> is assigned to <assignees>, not <login> — …` or `codeo: this checkout was locked by <user>, you are <login> — …`. Usually this means the issue is someone else's: the owner is the login on the last resume line of the pushed `init.md`, else its `Owner` row, and you must also be among the issue's assignees **when it has any** and be the login that took the lock (its `user:` line). If you are the recorded owner but not an assignee, the line ends `add yourself: github.sh issue assignee-add <N> <login>`; run it. Ask the owner, or take the work over for good with `/codeo:init #<N>`, whose resume path records you as the new owner. To go on once, without changing the owner, tell the skill in so many words that you are taking the workflow over: it runs `lock.sh verify --override "<your words>"`, which passes that one call and records an `override:` line under `## Notes` of `init.md`. A refusal that says ownership could not be checked (origin unreachable, or the issue unreadable) is not lifted by an override: fix the connection and run the step again. When `github.sh user whoami` cannot name a person, `/codeo:init` and `lock.sh take` stop with `codeo: <login> is a Bot account, not a person: sign in with your own GitHub login` or `codeo: cannot tell who you are: …`, and `lock.sh take` prints it as a `lock: TODO — no lock taken: …` line. Sign in with your own GitHub login; `CODEO_GITHUB_LOGIN` counts only in a hosted web session.

```
lock: TODO — could not read the workspace volume's name from /proc/self/mountinfo: fill the lock's volume line in by hand (docker volume ls on the host)
```

Another `lock: TODO` line, specific to a container lock, is `--sandbox needs a name of letters, digits, ., _ and -: the lock records a volume instead`. The sandbox name the dev container start script passes (the first line of the sandbox marker, else the clone folder's name) is not made of letters, digits, `.`, `_` and `-`, or does not start with a letter or digit, so the lock carries a `volume:` line instead of a `sandbox:` line. Give the sandbox a name made of those characters (`/codeo:close` removes the lock when the workflow ends, and the next lock records the sandbox).

**An `archive:` line from `/codeo:close`.** `/codeo:close` moves the dossier with `scripts/archive.sh` before it opens the pull request, and on a send-back or a stash moves it back with `scripts/archive.sh --undo`.

- **Symptom.** `/codeo:close` stops and reports one line that starts `archive:`. It reads `archive: <path> does not exist; nothing moved`, `archive: <path> already exists; nothing moved` or `archive: <path> is not tracked; nothing moved`, with `<path>` such as `.codeo/<N>` or `.codeo/done/<N>`. `archive: usage: archive.sh [--undo] <issue>` and `archive: not inside a git repository` are the script's other two refusals.
- **Cause.** The script checks before it moves anything and touches nothing when it refuses. The source folder is missing, the source folder has no file tracked by git, or the destination already exists, so that a move would nest the folder inside it. The path in the line is the one in the way.
- **Fix.** Look at the path the line names and settle it yourself: `/codeo:close` adds nothing to the line, does not merge and does not overwrite. Then run `/codeo:close` again; it works out where the workflow stands from the dossier and GitHub.

**A step that was interrupted.** Every step resumes from its dossier file in `.codeo/<N>/` and from GitHub, not from the conversation.

- **Symptom.** A session ended part way, a push failed, or a step is waiting on an answer.
- **Cause.** The session ended, a push failed, or a question was left unanswered.
- **Fix.** Run the same command again. An unanswered question is a `### Q<n>` heading in `.codeo/<N>/<step>.md` with an empty `**Answer:**`: write your answer under it and run the command again. A failed push is loud; the commit stays on your machine until the push lands, so push again before you continue elsewhere. `/codeo:close` is safe to repeat at any point. If `/codeo:init` stops half way, the next run reports a leftover local branch and the `git worktree remove --force <scratch>` and `git branch -D <branch>` commands that remove it; run them, then run `/codeo:init #<N>` again. Contributors to codeo can check a dossier's shape with `bash scripts/dossier-check.sh .codeo/<N>` (see [CONTRIBUTING.md](CONTRIBUTING.md)).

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

### Checks from /codeo:doctor

`/codeo:doctor` shows a table with one row per check (✅ or ❌) and reports every failure; `doctor.sh` prints plain `ok` or `fail` lines without `--markdown`. Each entry below is one check and the fix its own message gives. Paths in the messages below are your project's own.

**config.** `config.json not found at …/.codeo/config.json` means the project has no codeo state: run `/codeo:setup`. An `invalid JSON` message means the file does not parse; fix the file with `jq . .codeo/config.json`, which points at the error. A `schema … is newer than this plugin supports (1); update the plugin` message means the project was set up by a newer codeo: run the install command to get the latest release. A `config.json: missing <key>` message (`.schema`, `.repo.owner`, `.repo.name` or `.baseBranch`) means a required key is absent, and `config.json: repo.owner is still TODO-set-me` (or `repo.name`, or `baseBranch`) means `/codeo:setup` could not read it and wrote the marker: set the value in `.codeo/config.json`. Until you do, `plugin-pin`, `codename`, `config-keys`, `gh-scopes`, `board`, `suites` and, in a project with container scripts, `containers` also fail and report `skipped: config is unusable`, and so does `ruleset`, which reports `skipped: baseBranch is not set` instead only when `baseBranch` is itself `TODO-set-me` (a `baseBranch` key that is missing is `config is unusable`); `priority-labels` prints nothing, `schema` can still say `ok`, and `gh-auth`, `deps`, `overlays` and `superpowers` do not read the config.

```
fail config: config.json not found at /home/you/app/.codeo/config.json
fail schema: no usable schema value
```

**schema.** `no usable schema value` follows an unreadable config; fix the config. `N is newer than this plugin supports` means the plugin is older than the project's config; run the install command.

```
fail config: config.json: schema 2 is newer than this plugin supports (1); update the plugin
fail schema: 2 is newer than this plugin supports (1)
```

**plugin-pin.** Compares the version of the running plugin (its `plugin.json`) with `plugin.ref` in `.codeo/config.json`, without the `v`. Any difference fails, and the line names both versions and what to do: when the plugin is older than the pin, the install command that fetches the pinned release; when it is newer, to move the pin forward by setting `plugin.ref` in `.codeo/config.json` and `ref` under `extraKnownMarketplaces.codeo.source` in `.claude/settings.json` to the release you run and committing (see [docs/updating.md](docs/updating.md)). A `plugin.ref` that is not `vX.Y.Z` (a branch, say) is `ok` with `cannot verify`, as is a plugin whose own version cannot be read or is not a release version (a development build such as `1.0.15-dev`); a project with no `plugin.ref` is `ok` with `not pinned`. With an unusable config the line is `skipped: config is unusable`; fix the config first.

```
fail plugin-pin: this plugin is 1.0.13 but plugin.ref pins 1.0.14; install the pinned release with: curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash -s -- --version v1.0.14 (see docs/updating.md, Moving a project's pin)
```

A plugin newer than the pin says to move the pin instead:

```
fail plugin-pin: this plugin is 1.0.14 but plugin.ref pins 1.0.13; the pin is behind, so move it forward instead of downgrading: set plugin.ref in .codeo/config.json and ref under extraKnownMarketplaces.codeo.source in .claude/settings.json to v1.0.14 and commit (see docs/updating.md, Moving a project's pin)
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

**board.** `not readable: <numbers>` lists the board projects in `.codeo/config.json` (`board.projects`) that `gh project view` cannot open. Correct the number or the `board.owner`, and check `gh auth status` shows the `project` scope.

```
fail board: not readable: 9999
```

**priority-labels.** Checked only when `issue.priority` is `true`. `missing: …; create each with: …` prints the command that creates each missing label; run them. `cannot read the repository's labels` means `gh` could not read them: check `repo` in the config and your access.

**ruleset.** `<branch> does not require: <checks>` means the base branch's ruleset or branch protection lacks a required status check codeo relies on (`tests` and `qc-verdict`, or the names in `ci.requiredChecks`): add it to the ruleset in the repository's settings. `could not read rules for <owner>/<name>@<branch>` means the repository or branch in the config is wrong or `gh` cannot read it.

```
fail ruleset: main does not require: lint
```

**suites.** `not installed or unset: <suite>:<command>` means a suite's `build` or `test` command does not resolve on this machine: install the tool, or correct the command in `.codeo/config.json`.

```
fail suites: not installed or unset: api:make api:pytest
```

**deps.** `missing: …` names a tool `codeo` needs that is not installed (`jq`, `git`, or `bash>=4.3` with the version found): install it with your package manager.

**overlays.** Each `## <name>` heading in `.codeo/overlays/<skill>.md` must be an extension point of that skill, spelled `## <point>` with one space after the hashes, and used once. The message names the file, the heading and the points the skill has; rename or delete the section. `docs/extension-points.md` lists them. Two more failures: `<file>: no extension points for skill <skill>` means the file is named for a skill that has none (`setup`, `doctor` and `meta` have none, as does any name that is not a skill): rename the file to a skill that has them, or delete it. `extension-point registry not readable: <path>` means the plugin's own list of extension points cannot be read at that path (the plugin's `lib/extension-points.tsv`).

**superpowers.** `not installed; install it with: claude plugin install superpowers@superpowers-marketplace`: run that command (or the install command, which installs it). A `cannot verify` result is `ok`: the file `claude` keeps of installed plugins was not readable.

```
fail superpowers: not installed; install it with: claude plugin install superpowers@superpowers-marketplace
```

**containers.** Printed only when the project has `.devcontainer/codeo-container.sh` or `.sbx/codeo-sandbox.sh`. It fails for any of three causes, and reports every one that applies. `older than the plugin's templates or missing: <files>; refresh with: bash <plugin>/scripts/containers.sh --force` means a managed container script is older than the plugin's template or is missing: run that command (the message prints the plugin's folder in place of `<plugin>`). `locally edited: <files>` means a managed script has the plugin's revision but other content: review its diff before you refresh, since `--force` overwrites it. A script newer than the plugin's template does not fail: the line is `ok` with the note `newer than this plugin's templates: <files>; the plugin is behind the project, so set plugin.ref …`, and the fix is a newer `plugin.ref` and plugin, never `--force`, which refuses a newer file (the line names no `--force` command while one is newer). `the container scripts are present but .codeo/config.json has no plugin.repo and plugin.ref, so the container cannot install codeo; set them (see docs/container-templates.md …)` means the container has no pin to install codeo from: run `/codeo:setup --containers`, or set both `plugin.repo` and `plugin.ref` in `.codeo/config.json` by hand. The third cause is a config the templates cannot be rendered from (a missing or invalid `codename`, `TODO-set-me` in the repository or base branch, a malformed owner or name): the line is the first line of `containers.sh`'s refusal, for example `fail containers: codeo: config.json has no codename: run /codeo:setup --containers …`, and it names its own fix; fix the config key it names, then rerun. With an unusable config the line is `skipped: config is unusable`; fix the config first. When the wizard run through `curl | bash` prints the `refresh with:` line, the path in it is the temporary clone the wizard ran from, which is gone afterwards: run `containers.sh --force` from the installed plugin's folder instead.

```
fail containers: older than the plugin's templates or missing: .devcontainer/codeo-container.sh; refresh with: bash /home/you/.claude/plugins/codeo/scripts/containers.sh --force (it overwrites a locally edited file, so review its diff first)
```

### Installing and the pin

**`its source doesn't match its extraKnownMarketplaces entry`.** Adding the codeo marketplace at a second tag by hand fails, because the marketplace is already added at the first:

```
$ claude plugin marketplace add kbajpai/codeo@v1.0.14
Adding marketplace…✘ Failed to add marketplace: Cannot add marketplace "codeo": its source doesn't match its extraKnownMarketplaces entry in user or managed settings; add it from the source that entry lists, or change the entry.
```

Run the install command instead, which removes the marketplace and adds it at the tag you ask for (the latest, or the one after `--version`).

**A hand-edited `ref` does not take effect.** After you edit `ref` under `extraKnownMarketplaces.codeo.source` in a project's `.claude/settings.json`, `install.sh --scope project` still installs what the machine's codeo marketplace holds: the installer reads the machine's pin, not the project's file. Run `claude plugin marketplace remove codeo` first (from outside any project, to leave every project's settings file alone; it drops codeo from every project on the machine, so restore each as in [Restoring a project or local install](docs/updating.md#restoring-a-project-or-local-install)), then `install.sh --scope project` in the project. The install rewrites `ref` to the latest release; to keep an older one, run `install.sh --scope project --version <tag>` instead.

## Updating

Run the install command again. With no `--version` it installs the latest release. If that differs from what you have, it replaces codeo: one machine holds one codeo version, so the replace removes the codeo marketplace, which uninstalls codeo at every scope on the machine, and installs the new release at the scope you asked for. A plain run installs it at user scope, for you; `--scope project` installs it for the project; `--version <tag>` picks a release, and moving to an older one also replaces codeo ([docs/updating.md](docs/updating.md)):

```
install: release v1.0.14
install: superpowers already installed (user scope), left alone
✔ Successfully removed marketplace: codeo
Also uninstalled 1 plugin from this marketplace:
  codeo@codeo
The removal also deletes their saved options, secrets and data where it can.
To use a plugin again, add the marketplace back and reinstall the plugin.
install: codeo v1.0.13 -> v1.0.14 (user scope)
install: done - codeo v1.0.14, user scope, superpowers 7.0.2
install: restart any Claude Code sessions already open to load the plugins
```

Before you run the install command, read [`CHANGELOG.md`](CHANGELOG.md) for every release between yours and the new one; each entry opens with `Config schema`, `Shared state` and `Safe to bump mid-workflow`, which say what to check or finish first. Then restart any Claude Code sessions already open.

superpowers is left alone by the installer when it is already installed. Update it with `claude plugin update superpowers@superpowers-marketplace`, then restart any Claude Code sessions already open.

A replace drops every project and local install of codeo on the machine and prints a restore command for each. [docs/updating.md](docs/updating.md) covers [what a replace drops](docs/updating.md#what-a-replace-drops), [restoring a project or local install](docs/updating.md#restoring-a-project-or-local-install), [when an update fails](docs/updating.md#when-an-update-fails) and [moving a project's pin](docs/updating.md#moving-a-projects-pin).

A project with containers also runs `codeo update` on the host after a plugin update. It downloads the five host scripts (`codeo` itself, `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh` and `codeo-track.sh`) and then its man page `codeo.1`, printing `downloading <name>` and `downloaded <name>` for each script. A script that fails to download or is not a script changes nothing. The man page is the one part that cannot fail the update: a man page that cannot be downloaded or is not a man page, a `HOME` that is not set, or an install into `~/.local/share/man/man1` that fails prints one `codeo: note: <what>; the man page was not updated` line on stderr and the update goes on. When the man page was installed, its own four lines (`downloading codeo.1`, `downloaded codeo.1`, `installing codeo.1` and `installed codeo.1`) are printed after `codeo-track.sh`, and the last line is `updated codeo, its four scripts and its man page`. When it was not, those four lines are not printed and the last line is `updated codeo and its four scripts`. See [.devcontainer/README.md](.devcontainer/README.md). An installed `codeo` that predates the man page does not fetch it, so run `codeo update` a second time to install the page.

## Uninstalling

Uninstall codeo for you:

```
$ claude plugin uninstall codeo@codeo
✔ Successfully uninstalled plugin: codeo (scope: user)
```

Run in a project, the bare command acts on the copy you installed for yourself when there is one: with a user-scope copy and a project-scope install side by side, it uninstalls the user-scope copy and leaves the project's install in place:

```
$ cd /home/you/app
$ claude plugin uninstall codeo@codeo
✔ Successfully uninstalled plugin: codeo (scope: user)
```

When codeo is installed there at project scope and nowhere at user scope, `claude` refuses, and the scope must be named:

```
$ claude plugin uninstall codeo@codeo
✘ Failed to uninstall plugin "codeo@codeo": Plugin "codeo@codeo" is enabled at project scope (.claude/settings.json, shared with your team). To disable just for you: claude plugin disable codeo@codeo --scope local
```

`claude plugin uninstall codeo@codeo --scope project`, run in the project, uninstalls it and removes `codeo@codeo` from `enabledPlugins` in the project's `.claude/settings.json`; the `codeo` entry under `extraKnownMarketplaces` stays, so the marketplace is still declared.

To remove codeo and its marketplace together, which also uninstalls codeo at every scope on the machine:

```
$ claude plugin marketplace remove codeo
✔ Successfully removed marketplace: codeo
Also uninstalled 1 plugin from this marketplace:
  codeo@codeo
The removal also deletes their saved options, secrets and data where it can.
To use a plugin again, add the marketplace back and reinstall the plugin.
```

Every project-scope and local install is gone afterwards, whichever project you ran it from; the installer does the same on a replace and prints a restore command for each (see [Restoring a project or local install](docs/updating.md#restoring-a-project-or-local-install)). Run it from outside any project (`cd ~` first): then it leaves every project's `.claude/settings.json` alone. Run inside a project that declares codeo, it also removes `codeo@codeo` from that project's `enabledPlugins` and the `codeo` entry from its `extraKnownMarketplaces`, and the file shows as modified in `git status`.

superpowers is separate: `claude plugin uninstall superpowers@superpowers-marketplace` (add `--scope project` for a project-scope install).

What stays in each project that used codeo, unless you ran one of the commands above inside it:

- `.codeo/`, with the config and every dossier, committed to the project's repository
- `docs/plans/`, the plans
- `.claude/settings.json`, which still declares both marketplaces and plugins

To take codeo out of a project, delete `.codeo/` and `docs/plans/` (or keep the plans), and remove the `codeo` entries from `extraKnownMarketplaces` and `enabledPlugins` in `.claude/settings.json`, then commit.

## The skills

The six pipeline skills run in order inside one workflow. Each one other than `issue` owns one dossier file under `.codeo/<issue>/`; `issue` keeps its dossier on the intake branch as `.codeo/intake/<N>/issue.md` until `/codeo:init` adopts it; `triage` and `cleanup` run outside the workflow lock, between workflows, and a project's role guard (see [`.devcontainer/README.md`](.devcontainer/README.md#roles-and-the-guard)) keeps each skill in the checkout it belongs in; `setup` and `doctor` set a project up and check it; `meta` is standalone and lock-free like `doctor`, and shows the host record. `triage` and `cleanup` each keep a run in `.codeo/intake/triage/<YYYY-MM-DD>.<login>.md` and `.codeo/intake/cleanup/<YYYY-MM-DD>.<login>.md`, a second run the same day in `<YYYY-MM-DD>.<login>.2.md`. `/codeo:triage` resumes only your own unfinished run, from any day, and never rewrites an older run file named `<YYYY-MM-DD>.md`, which belongs to nobody. Committing a triage or cleanup run pushes only your own run files, plus the triage ledger and the cleanup removal records. [`docs/skills.md`](docs/skills.md) describes each one: what it does, what it reads and writes, what it hands off to and never does, and its extension points.

| Skill | Purpose |
|-------|---------|
| [`/codeo:issue`](docs/skills.md#issue) | Turn a raw idea or finding into a well-formed GitHub issue through a question-and-answer pass |
| [`/codeo:init`](docs/skills.md#init) | Start work on a Ready issue: claim the branch, write its dossier, take the lock, hand off to plan |
| [`/codeo:plan`](docs/skills.md#plan) | Explore, ask, and document a change as a reference doc or implementation plan, and check its footprint against every other workflow in flight |
| [`/codeo:implement`](docs/skills.md#implement) | Execute the approved plan task by task through the superpowers execution skills, deploy to a shared environment under its lease when the plan needs it, build, and hand off to QC |
| [`/codeo:qc`](docs/skills.md#qc) | Check the build, the suites, the criteria, the documentation and an independent review, read what the environment runs, and route forward or back |
| [`/codeo:close`](docs/skills.md#close) | Open the pull request, wait for the merge, route review feedback, a conflict with the base branch or a moved base back, verify the merge, clean up and release the lock; also the way to stash or abandon a workflow |
| [`/codeo:triage`](docs/skills.md#triage) | Find the loose ends development left behind and route them to issues |
| [`/codeo:cleanup`](docs/skills.md#cleanup) | Print the commands that remove finished issues' containers; it proves each one first and runs nothing; tell it which removals you did and it stops listing them |
| [`/codeo:meta`](docs/skills.md#meta) | Show the record of the host that created this container or sandbox: machine, OS, CPUs, memory, engine and network; it reads one file and writes nothing |

[`/codeo:setup`](docs/skills.md#setup) writes `.codeo/` with a starter `config.json` and creates `docs/plans/`;
[`/codeo:doctor`](docs/skills.md#doctor) checks the whole set-up — config, schema, the plugin pin, codename, config keys, GitHub login and scopes, board, branch ruleset, suites, dependencies, overlays and superpowers (thirteen checks, plus `priority-labels` when `issue.priority` is `true` and `containers` when the project has container scripts) — and reports every failure.

A project shapes a skill without editing it through overlay files, `.codeo/overlays/<skill>.md`.
Each skill's extension points are listed in `docs/skills.md` and documented in
`docs/extension-points.md`, which also gives the file format. The dossier and hand-off protocols are
in `docs/dossier.md` and `docs/handoff.md`.

## More documentation

- [`docs/quickstart.md`](docs/quickstart.md): from a bare host to a running `codeo home` and one issue
- [`docs/skills.md`](docs/skills.md): each skill, what it reads and writes, what it hands off to
- [`docs/extension-points.md`](docs/extension-points.md): the overlay files and the format of each extension point
- [`docs/dossier.md`](docs/dossier.md): the dossier files under `.codeo/<issue>/` and their protocol
- [`docs/handoff.md`](docs/handoff.md): how a workflow moves between steps, sessions and machines
- [`docs/home-checkout.md`](docs/home-checkout.md): the home checkout, the role guard and the tracking comment
- [`docs/container-templates.md`](docs/container-templates.md): the dev container and sbx sandbox files codeo writes, managed or seed, and where each name comes from
- [`docs/updating.md`](docs/updating.md): updating, replacing, restoring and moving a project's pin
- [`docs/skills-inventory.md`](docs/skills-inventory.md): the rules the skills carry, one line each, pinned by a test
- [`docs/release-checklist.md`](docs/release-checklist.md): the engineer's own steps to cut a release, in order
- [`.devcontainer/README.md`](.devcontainer/README.md): the dev container, roles and the `codeo` host command
- [`CHANGELOG.md`](CHANGELOG.md): every release, with its config schema, shared state and mid-workflow safety

## Contributing

Working on codeo itself (the dev container, the tests, the dossier checker): see [`CONTRIBUTING.md`](CONTRIBUTING.md). A change that belongs in the changelog adds its entry as `changelog.d/<N>.md`, where `<N>` is the issue number; `CHANGELOG.md` is edited only by `bash tools/changelog.sh assemble` at release time.
