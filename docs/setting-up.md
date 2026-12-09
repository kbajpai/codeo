# Setting a project up

How to set a project up for codeo: create the config, check it with the doctor, run on the host, and adopt the dev container and sandbox files.

[README](../README.md)

Run these once, in the project's git repository, inside Claude Code, after installing the plugin. Each skill runs a script, and the script's own output is what the skill reports.

### 1. Run /codeo:setup

It creates `.codeo/` with a starter `config.json` (the schema, the repository's owner and name read from the `origin` remote, the base branch read from `origin/HEAD`, and empty `suites` and `resources`), a `.codeo/.gitignore` for the per-checkout files, and `docs/plans/`. A value it cannot read is written as `TODO-set-me` and named on stderr. Until you replace it, `/codeo:doctor` fails `config` (`config.json: repo.owner is still TODO-set-me`, and likewise `repo.name` or `baseBranch`) and the checks that read the config cannot run: `plugin-pin`, `plugin-allow`, `codename`, `config-keys`, `gh-scopes`, `board`, `suites` and, in a project with container scripts, `containers` report `skipped: config is unusable`, and so do `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags` and `ruleset-claims`, which report `skipped: baseBranch is not set` instead only when `baseBranch` is itself `TODO-set-me` (a `baseBranch` key that is missing is `config is unusable`); `priority-labels` prints nothing, `schema` can still say `ok`, and `gh-auth`, `deps`, `overlays`, `superpowers` and, in a dev container, `image` do not read the config. It refuses to overwrite a `config.json` that exists, unless `--containers` is the only option besides `--codename`: that runs on an existing config and adds a missing `codename` and `plugin` pin (see [Adopting codeo with containers](#adopting-codeo-with-containers)). `--stack <name>` records a stack name; `--codename <name>` records the project's codename (2-30 characters of lower-case letters, digits and single hyphens, starting with a letter); `--containers` also writes the dev container and sandbox files. In a project cloned from a GitHub repository whose `origin` points at it, `setup` prints:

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

Every key is in [Configuration](configuration.md). The one thing most projects set first is `suites`, the build and test commands `/codeo:implement` and `/codeo:qc` run. A suite names itself and gives its commands:

```json
{
  "suites": [
    { "name": "app", "build": "npm run build", "test": "npm test" }
  ]
}
```

`board`, `models` and everything else optional are written by hand; setup does not write them. `/codeo:setup --codename <name>` also writes `codename`, `--containers` writes `codename` and the `plugin` pin, and `--stack <name>` writes `stacks`.

### 3. Run /codeo:doctor

It checks that everything the workflow needs is in place and reports every failure, not only the first. Fix what it reports (see [Troubleshooting](troubleshooting.md)) and run it again until it ends clean. With a logged-in `gh` and superpowers installed it shows:

<details>
<summary>The /codeo:doctor table</summary>

| Check | Status | Detail |
|---|---|---|
| config | ✅ | config.json is valid |
| schema | ✅ | supported (plugin understands up to 1) |
| plugin-pin | ✅ | not pinned |
| plugin-allow | ✅ | not pinned |
| codename | ✅ | not set |
| config-keys | ✅ | every key is known |
| gh-auth | ✅ | gh api user succeeded |
| gh-scopes | ✅ | no board configured; the project scope is not needed |
| board | ✅ | no board configured |
| ruleset | ✅ | main requires: tests qc-verdict from GitHub Actions |
| ruleset-base | ✅ | main has pull_request, non_fast_forward and deletion |
| ruleset-review | ✅ | main requires 1 approving review(s), code-owner review on |
| ruleset-bypass | ✅ | no actor bypasses main always or exempt |
| ruleset-branches | ✅ | chore/**, docs/**, feat/** and fix/** block deletion and force-push |
| ruleset-tags | ✅ | not checked, no plugin.repo is set |
| ruleset-claims | ✅ | no active branch ruleset blocks codeo-claim/** or codeo-live/** |
| suites | ✅ | 0 suite(s), every build and test command resolves |
| deps | ✅ | jq, git, bash 5.3.9(1)-release |
| overlays | ✅ | none |
| superpowers | ✅ | installed |

</details>

`bash scripts/doctor.sh` prints the same checks as plain `ok` and `fail` lines, and `bash scripts/doctor.sh --markdown` prints the table above, which is what `/codeo:doctor` passes. Both forms exit 1 when any check failed and 0 when none did. Any other argument prints `usage: doctor.sh [--markdown]` on stderr and exits 2.

That is what a project sees when its base branch has the rulesets. A new repository has none yet, so the `ruleset` row shows ❌ (`main does not require: tests qc-verdict`, or `could not read rules`) until the base branch requires the checks `tests` and `qc-verdict`, or you list your own under `ci.requiredChecks` (see [Configuration](configuration.md)), and the rows `ruleset-base`, `ruleset-review`, `ruleset-bypass` and `ruleset-branches` show ❌ until the base branch requires a reviewed pull request (with a CODEOWNERS file), refuses force-push and deletion, has no `always` or `exempt` bypass, and the branch prefixes codeo cuts are protected too. `ruleset-claims` is ✅ on a repository with no rulesets (no ruleset blocks the claim and signal branches) and fails only when one does. `ruleset-tags` is ✅ `not checked` when `plugin.repo` is unset or names another repository, and shows ❌ only when `plugin.repo` names this repository and no tag ruleset keeps the `v*` tags from being created, moved or deleted. When `gh` cannot read the rules or the rulesets, the rows that need them show ❌ with the cause. In this repository `bash tools/rulesets.sh apply` creates all of them; see **ruleset.** and the rows after it in [Checks from /codeo:doctor](troubleshooting.md#checks-from-codeodoctor). The `plugin-allow` row is ❌ in a project that pins the plugin until the default branch carries the config that does (`cannot read origin/main:.codeo/config.json`); it is ✅ `not pinned` otherwise.

Five more checks print only in some places: `priority-labels` when `issue.priority` is `true`, `containers` when the project has container scripts (`.devcontainer/codeo-container.sh` or `.sbx/codeo-sandbox.sh`), `agy` when the configured `review.agy.command` is found or any `review.agy.*` key is set (informational, always `ok`), `tools` in a dev container when `.codeo/config.json` lists `tools`, and `image` in a dev container that is not a sandbox, when the clone has `.devcontainer/scripts/image-check.sh`; see **priority-labels.**, **containers.**, **agy.**, **tools.** and **image.** in [Checks from /codeo:doctor](troubleshooting.md#checks-from-codeodoctor).

Then commit `.codeo/` and `docs/plans/`; the config is shared by everyone who works on the project.

## Running on the host

The home role runs `/codeo:issue`, `/codeo:init`, `/codeo:triage` and `/codeo:cleanup` in a clone named `<codename>-home`. A project with its own role guard refuses a skill outside its checkout, and the plugin's edit guard refuses project edits in a home checkout (see [The edit guard](home-checkout.md#the-edit-guard)). The project needs a GitHub repository whose `origin` remote points at it; a project board is optional.

On the host, `codeo go <N>` and `codeo done <N>` run from the home clone: `CODEO_HOME_CLONE`, else the current directory when its role is `home`; anywhere else they stop with `is not a codeo home checkout`. `codeo go` runs `/codeo:init #<N> --approved` headless through `claude -p`, so the issue starts without the review stop (see [Your first workflow](first-workflow.md)); `codeo done` proves the issue finished before it removes the container.

**Starting issue containers from the home container.**

This is optional. With the host service, `/codeo:init` run in the home container starts the issue's container on the host itself; without it, `/codeo:init` prints the manual commands. On the host, in this order:

1. Run `codeo update`, so the host has the current scripts. A launcher that predates the host service does not know `codeo-serve.sh` and `codeo-pool.sh`: its first `codeo update` replaces the launcher, from `main`, and the second downloads them. From then on, in codeo's own repository, `codeo update` downloads from the newest release tag, never from `main`. In another project it downloads them from the project's base branch, so first run `bash <plugin>/scripts/containers.sh --force` and commit and push the refreshed files there.
2. Add `openssh-client` to the `apt` line of the project's `.devcontainer/Dockerfile` when it is not there (codeo's own already has it) and commit and push it to the base branch. Pull it in the clone you run `codeo` from, then run `codeo home --rebuild` there: the image is built from the clone the command runs in only when that clone is on the base branch, and from the base branch on the remote when it is on another branch, so pull the change on the base branch first, or the image is built without `ssh`, and `codeo serve check` does not look inside the container.
3. Run `codeo serve install`, then `codeo serve check`, which prints the host platform; whether the `authorized_keys` line and `serve.conf` are present; a `serve.conf login:` line only when `serve.conf` records no login or one other than the login `gh` answers; whether the `<codename>-serve-<owner>` volume (`codeo-serve-<owner>` for codeo itself) is present; and, when `docker` is there, whether the home container mounts that volume (`mounts`, `does not mount … run codeo home --rebuild`, or `not found`, which does not fail the check). It exits 1 when a part is missing, the recorded login is absent or differs, or the home container lacks the mount. It needs `gh` signed in on the host and does not contact `sshd`.
4. Make sure `gh` works under `sshd`, because every start on the host runs the tracker's `confirm` step: log in to the host with `ssh` and run `gh auth status` in that login shell; it must show you signed in. Where `gh` keeps its token in a keyring (the default on macOS and on a desktop Linux), a session under `sshd` cannot read it and every start fails; run `gh auth login --insecure-storage` as the engineer who owns the install, which keeps the token in `gh`'s hosts file instead (in plain text, which is its cost).
5. In a project that already has `.codeo/overlays/init.md`, bring that file up to date: it is a seed, so codeo never rewrites it, and `/codeo:init` keeps printing the manual commands until the file holds the "Try the host service first" paragraph. Delete the file, keeping a copy of any edits of your own, and run `bash <plugin>/scripts/containers.sh`, which writes the absent file from the template, or copy that paragraph from `<plugin>/templates/containers/.codeo/overlays/init.md` by hand, and commit and push it to the base branch.
6. In every project, pull the base branch in the home container's clone: `/codeo:init` reads the overlay and `.devcontainer/scripts/home-launch.sh` from that clone, `codeo home --rebuild` keeps an existing clone, and nothing else pulls it. The pull brings the files pushed in steps 1, 2 and 5 into a home container that already exists.

`sshd` must run and be reachable from containers. On macOS turn on Remote Login; on WSL2 run `sshd` inside the distribution and install the container engine there too, because Docker Desktop's WSL integration is not supported. `tests/serve-live.sh` has run on a Linux host, on a Mac and in a WSL2 distribution; starting an issue's container from the home container is verified on Linux and, through the pool, on the Mac, and not on WSL2.

To start containers on more hosts, run `codeo serve add <name> <user>@<address>[:<port>]` on the home machine for each (port 22 when none is given), `codeo serve hosts` to list them and `codeo serve remove <name>` to take one out. The host needs `codeo` installed and `codeo update` run on it, `sshd` and a container engine, and your own SSH login to it must work without a prompt. The host's `gh` is signed in as the same login and readable under `sshd` ([a pool of hosts](../.devcontainer/README.md#a-pool-of-hosts) says how). `add` sends your GitHub login and the host records it; a host that already records another login refuses and says which, and `codeo serve install` there as that login, or `codeo serve uninstall` first, is the way out. `/codeo:init` then starts each new issue's container on the next host that answers. The pool is the file `pool.conf` in `~/<codename>` (`~/codeo` for codeo itself) on the home machine, and the host used last is recorded in `/workspaces/.codeo-pool` in the home container.

Four environment variables change the defaults: `CODEO_SERVE_PORT` is the `sshd` port the home container connects to (22), `CODEO_SERVE_HOME` is the directory that holds `serve.conf` and `pool.conf` (`CODEO_HOME`, else `~/<codename>`, which is `~/codeo` for codeo itself), `CODEO_SERVE_DIR` is the directory in the home container that holds `client.conf` (or `pool.conf`), `id_ed25519` and `known_hosts` (`~/.config/codeo-serve`), and `CODEO_POOL_STATE` is the cursor file in the home container. After changing the port, take every enrolled pool host out with `codeo serve remove <name>`, run `codeo serve uninstall` and then `codeo serve install`, and put each host back with `codeo serve add`: the reinstall makes a new key, and `remove` needs the old one. The full steps are in [*Starting an issue's container from the home container*](../.devcontainer/README.md#starting-an-issues-container-from-the-home-container) and [*A pool of hosts*](../.devcontainer/README.md#a-pool-of-hosts).

See [docs/home-checkout.md](home-checkout.md) for the home checkout, the guard and the tracking comment, and [.devcontainer/README.md](../.devcontainer/README.md) for the dev container.

## Adopting codeo with containers

A project that wants codeo's dev container and sbx sandbox files has two ways to adopt them. Both need the same things first: the repository exists on GitHub, the clone's `origin` remote points at it, and `gh` is logged in with access to it. codeo never creates a repository. The one-command way checks all three and stops with `init: fail preflight` when one is missing.

Four more conditions decide whether the result works:

- **The repository is public.** The container route builds the image from the clone's own `.devcontainer` or from `https://github.com/<owner>/<repo>.git`: `codeo home` builds from a clone with a `.devcontainer/Dockerfile` that the script runs from or `codeo` is started in only when it is on the base branch and its `origin` is this repository, `codeo issue` uses that clone only when it is on the issue's branch and otherwise builds that branch from the remote and says why, `CODEO_REPO_URL` set means no clone is used, and `CODEO_CONTEXT` overrides all of it (see [which Dockerfile a build uses](../.devcontainer/README.md#which-dockerfile-a-build-uses)). The container clones the repository inside itself, and the `codeo` command, its scripts, its man page and the project's `codeo` install line (under *The project's `codeo` command* below) download from `raw.githubusercontent.com`. The image build's Git URL, the container's clone and the `raw.githubusercontent.com` downloads use no credentials (the `codeo issue` branch lookup uses the host's own `git`, which can use the host's credentials). For a private repository the install line, `codeo issue <N>`, `codeo go <N>`, `codeo update` and the container's clone fail with no explanation. The workarounds are narrow. `CODEO_CONTEXT` (the `.devcontainer` directory of a local clone) builds the image without fetching it, but the container still clones from `CODEO_REPO_URL` with no credentials, so a private repository's container still fails at the clone. `CODEO_RAW_URL` names another base URL the `codeo` command downloads `codeo`, its six scripts, its man page and `SHA256SUMS` from (a missing `SHA256SUMS` is one note and the downloads go unverified in codeo's own repository, and silently so in another project; a missing man page is one note), and a script already in `CODEO_HOME` is not downloaded again. The sandbox route's clone is made by the host's own `git`. codeo does not test a private repository and has no authenticated fetch. The wizard prints a note when `gh` reports the repository private; it is a note, not a refusal.
- **The home checkout's folder is named `<codename>-home`.** The clone you run `/codeo:setup --containers` or the wizard in is a home checkout only under that name. The role guard decides it (`.devcontainer/scripts/role.sh`): On the host, a clone is a home checkout when its folder is named `<codename>-home`, it holds no lock and it is on the base branch; a host clone with no lock in a differently named folder reads as `stray`, and the home skills (`/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`) are refused there. (A clone inside a container in a folder named neither `<codename>-home` nor `<codename>-<N>` is not guarded at all.) Both ways end by printing the name the folder needs and whether the current folder has it; rename or re-clone the folder when it does not.
- **The project's clone is not at `~/<codename>`.** The `codeo` command keeps its scripts and sandbox clones in `~/<codename>` (`CODEO_HOME`), and the codename defaults to the repository's name. When `CODEO_HOME` is unset and `~/<codename>` is a git checkout, the commands that keep files there (`home`, `issue`, `shell`, `list`, `default`, `update`, `go` and the sandbox forms of `open`, `rm` and `done`) stop with "is a git checkout; set CODEO_HOME". `help`, `--version` and a container's `rm` and `done` do not. Keep the project's clone elsewhere, or set `CODEO_HOME` to another directory.
- **One `codeo` command serves one project per machine.** The rendered `codeo` command is installed as `~/.local/bin/codeo`, the same name and path as codeo's own command and as every other adopted project's, and it carries its project's codename and repository. Installing a second project's command at that path replaces the first, and `codeo` on `PATH` is whichever project's command was installed last; `codeo issue 5` then works on that project's repository, `codeo go 5` starts its issue 5 and `codeo rm 5` removes that project's `<codename>-5`. To work with two projects, install each command under its own file name, for example `~/.local/bin/<codename>`; for a renamed command leave out the two `completion` redirects at the end of the install line, which run `~/.local/bin/codeo` and write the files named `codeo` and `_codeo`; renaming the file is enough, because the command keeps its files in `~/<codename>` (a different directory for each codename) and `codeo update` replaces the file it runs as. The command's messages and the `codeo rm <N>` a workflow prints still say `codeo`: type the renamed command in its place.

In a command below, `<plugin>` is the installed plugin's directory. `bash .devcontainer/scripts/codeo-root.sh` run inside a project that has the container scripts prints it and exits 0, or exits 1 with one `codeo-root:` line when it finds no installed codeo (`CODEO_ROOT` overrides the lookup; one set to a directory without `scripts/lock.sh` fails). Otherwise it is the `installPath` recorded for `codeo@codeo` in the plugin registry, `~/.claude/plugins/installed_plugins.json` (an entry for another project is skipped; `CLAUDE_CONFIG_DIR` replaces `~/.claude`), a directory under `~/.claude/plugins/cache/` in a default install, and the command fails when that directory has no `scripts/lock.sh`.

**One command.** From inside the project's clone, run:

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/scripts/codeo-init.sh | bash -s -- --env containers
```

The command fetches the newest release (the highest `vX.Y.Z` tag) and works from the first release that ships `scripts/codeo-init.sh`; a release without it ends `init: fail fetch: <tag> has no scripts/codeo-init.sh`, and until one ships it, run `bash <plugin>/scripts/codeo-init.sh --env containers` from a checkout of codeo or the installed plugin instead. `CODEO_PLUGIN_URL` is the git URL the newest release tag is looked up in and cloned from (`https://github.com/<repo>.git`, `<repo>` being `CODEO_PLUGIN_REPO`, default `kbajpai/codeo`); set it to a mirror that serves the same repository's tags. A fork sets `CODEO_PLUGIN_REPO` to `<owner>/<name>` instead, because that is the repository written as `plugin.repo`. `/codeo:setup` and `/codeo:doctor` look the plugin pin up at the same URL.

`scripts/codeo-init.sh` fetches its own release when it runs alone like this, installs the plugins, writes `.codeo/config.json`, writes the container files and then runs the `/codeo:doctor` checks. It asks a few questions (codename, scope, the environment, `none` or `containers`, unless `--env` is given, and whether to add a suite) only at a terminal, and only for what a flag did not answer; `--yes` takes every default. Its other flags are `--codename <name>`, `--scope user|project`, `--version vX.Y.Z`, `--suite <name>:<paths>:<build>:<test>` (repeatable; the build command cannot contain a colon, only the test command may) and `--skip-install`, which leaves the plugin install to you. Each step prints one line, `init: ok <step>`, `init: skip <step>` (nothing to do, for example a config that already exists and is kept) or `init: fail <step>: <reason>`, `init: note: <text>` (a note that is not a step and does not change the exit status), and the doctor's lines follow. The steps run in this order: `preflight` (the repository exists and `gh` can see it), `install`, `config`, `suite` (one per `--suite`), `config` again for the plugin pin the container installs, and `containers`. The exit status is 0 when every step and every doctor check passed, 1 otherwise and 2 for a usage error. Running it again is safe: the config is kept, apart from the suites, the plugin pin and a missing codename its flags add (a config without a codename gets the one given or derived), and a codename that differs from the config's is ignored with one `init: skip codename` line; the container files are written only where absent, and the `containers` line counts those written and those kept.

A repository with no commit yet has no `origin/HEAD`, and the wizard then prints `init: fail config: baseBranch is TODO-set-me (the clone has no origin/HEAD: …)` and `init: skip containers: baseBranch is not set` in place of the lines below; the first run has already written `.codeo/config.json` with `baseBranch` set to `TODO-set-me`, and a rerun keeps that config and stops with `init: fail config: config.json: baseBranch is TODO-set-me; set baseBranch in .codeo/config.json to the repository's base branch`. Set `baseBranch` in `.codeo/config.json` to the branch (for example `main`) and run the wizard again; the config is kept, so nothing else changes. To avoid the failure, push the first commit and run `git remote set-head origin <base>` before the first run.

The block below is an example of the output of a run on a Linux host with `--yes --skip-install --env containers --codename shopdemo` and one `--suite` per suite (`api`, `web` and `k8s`), in a clone of a repository with one commit on `main` and `origin/HEAD` set, with `dotnet`, `npm` and `kubectl` on the host's `PATH` and the superpowers plugin installed (without them doctor prints `fail suites` and `fail superpowers` lines in place of the two `ok` lines), whose `.devcontainer/Dockerfile` was already in place (the example's), which is why `init: ok containers:` reports 28 written and 1 kept; a project with no Dockerfile yet gets all 29 written. `--skip-install` is why the install step prints `init: skip`, and the `fail ruleset*` lines and `fail plugin-allow` are the expected failures on a new repository (see below). The block is that run's output up to the `containers` line and doctor's lines; the wizard also prints the `init: note:` lines described here, which are not in the block. When the plugin pin is written with a `plugin.ref` and the commit the tag points at cannot be looked up, the second `config` step prints `init: note: could not resolve plugin.sha for <tag>, so plugin.ref is written alone; add plugin.sha to .codeo/config.json to pin the commit` just before its `init: ok config: plugin pin <tag>` line, ahead of the `containers` line. The other notes print after the `containers` line, before doctor's lines: when it kept a seed file, `init: note: kept files are yours and are not checked against the templates …` (the sentence ends by pointing at `docs/container-templates.md`, Managed and seed files), and, when the containers step ran and the config has a codename, `init: note: the home checkout is a clone whose folder is named <codename>-home; this folder is '<folder>'`, followed, only when the folder is named otherwise, by `init: note: rename or re-clone it as <codename>-home to run the home skills (/codeo:issue, /codeo:init, /codeo:triage, /codeo:cleanup) here`. When `gh` reports the repository private, a note follows the `preflight` line: `init: note: <owner>/<repo> is private; the container route and the codeo command fetch GitHub URLs without credentials and fail for a private repository …`. It is a note, not a refusal; the run goes on:

<details>
<summary>The 29-line output of a codeo-init.sh run</summary>

```
init: ok preflight: kbajpai/rodeo2 exists and gh can see it
init: skip install: --skip-install
init: ok config: .codeo/config.json written
init: ok suite: api
init: ok suite: web
init: ok suite: k8s
init: ok config: plugin pin v1.0.14 (the container installs it)
init: ok containers: 28 written, 1 kept
ok config: config.json is valid
ok schema: supported (plugin understands up to 1)
ok plugin-pin: this plugin is 1.0.14, as plugin.ref pins
fail plugin-allow: cannot read origin/main:.codeo/config.json
ok codename: shopdemo
ok config-keys: every key is known
ok gh-auth: gh api user succeeded
ok gh-scopes: no board configured; the project scope is not needed
ok board: no board configured
fail ruleset: main does not require: tests qc-verdict
fail ruleset-base: main lacks: pull_request, non_fast_forward, deletion
fail ruleset-review: main requires 0 approving review(s), code-owner review off
fail ruleset-bypass: no active ruleset targets main
fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/** docs/** feat/** fix/**
ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository
ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**
ok suites: 3 suite(s), every build and test command resolves
ok deps: jq, git, bash 5.3.9(1)-release
ok overlays: 11 section(s) in 8 file(s)
ok superpowers: installed
ok containers: managed scripts match the templates
```

</details>

**Inside Claude Code.** With the plugin installed, run `/codeo:setup --containers`; add `--codename <name>` to choose the codename. It writes `.codeo/config.json` as [step 1](#1-run-codeosetup) describes, then the container files. It also writes `codename` (the repository's name made to fit the codename rule, when `--codename` is not given) and the plugin pin `plugin.repo` and `plugin.ref` (the newest release of codeo) and `plugin.sha` (the commit that tag resolves to, when it can be resolved), so the files and the config agree and the container installs codeo; with no release to find, it says so in one line and still writes the files. In a project that already has a config, `/codeo:setup --containers` alone (or with `--codename <name>`, when the config has no codename) adds a missing `codename` and a missing pin to it and writes the container files, and changes nothing else in the config.

Either way, the files written are the managed scripts and the seeds. The managed files are `.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo-host.sh`, `.devcontainer/codeo-track.sh`, `.devcontainer/codeo-serve.sh`, `.devcontainer/codeo-pool.sh`, `.sbx/codeo-sandbox.sh`, the man page `.devcontainer/codeo.1` and the scripts under `.devcontainer/scripts/`; `bash <plugin>/scripts/containers.sh --force` rewrites them and `/codeo:doctor` checks that they match. The seeds are yours to edit and are never overwritten: `.devcontainer/Dockerfile`, `.devcontainer/devcontainer.json`, `.sbx/claude-image` and one for each of the eight workflow skills in `.codeo/overlays/`. [docs/container-templates.md](container-templates.md) lists each file, where its names come from and where your own toolchain goes. The sandbox uses Docker's pinned image and does not get the project's toolchain, which the dev container does (see [docs/container-templates.md](container-templates.md)).

**agy, the optional second reviewer.** The dev container's image installs agy, the Antigravity CLI, which `/codeo:qc`, `/codeo:plan`, `/codeo:issue` and `/codeo:triage` can use as a second reviewer when the engineer asks for it. Signing in is optional: while agy is installed and not signed in, the start script lists ``agy (optional second reviewer) is installed but not signed in: run `agy` and sign in, or ignore this to review with Claude only`` among its to-dos; when agy is installed but its sign-in could not be checked, the line reads `is installed but not verified as signed in` instead. Sign in later by running `agy` once in a terminal (the container's shell in a container), or ignore the line and review with Claude alone. In the dev container, `~/.gemini` is not on a volume (only `~/.config/gh` and `~/.config/git` are), so a rebuild signs agy out; sign in again by running `agy` in a terminal. Elsewhere the credentials survive where the home directory does. See [the second reviewer](review-engine.md#limits).

**The host record.** A container or sandbox cannot see the machine it runs on, so `codeo-host.sh` reads the host's facts and the launcher (`codeo home` or `codeo issue <N>` for a container, `codeo issue --sandbox` for a sandbox) writes them into `~/.codeo-host` inside the container or sandbox when it creates it. The file is outside the clone and the `/workspaces` volume, so it is never committed or pushed. It holds the host's machine name, user, OS and version, architecture, CPUs, memory (rounded to the nearest GiB, on macOS and Linux alike), container engine (and, for a sandbox, `sbx <version>`, such as `sbx v0.54.1`), LAN IP (the private address of the interface the default route uses; when the default route gives none, the Docker and libvirt bridge interfaces and the tunnel interfaces (names starting `tailscale`, `wg`, `tun`, `tap`, `utun` or `zt`) are skipped (`ip -o -4 addr`; without `ip`, `hostname -I` skips only the default Docker bridge, 172.17.*, and a pick in 172.16/12 reads `(from hostname -I, interface not known)`); IPv4 10/8, 172.16/12, 192.168/16, 100.64/10 and 169.254/16 count, and so do IPv6 fc00::/7 and fe80::/10 when a probe returns one (`hostname -I` can list them; `ip -o -4` and `ipconfig` give IPv4); a host whose address is public records `unknown: the host's address is public, so it is not recorded`, and a value that is not an address (first octet 0, 127 loopback, or 224-255 multicast and reserved; an IPv6 `::`, `::1` or `ff…`; a malformed one) reads `unknown: <tool> printed nothing usable`; under WSL2 the address and the memory are read inside the WSL VM, not on the Windows machine, and each reads `(WSL2 VM, <distro>)` after the value (the address reads `(WSL2 VM, <distro>)` unless `wslinfo --networking-mode` prints `mirrored`, where the address is the Windows machine's and reads plain; the memory caveat holds in both modes), while under WSL1 they are the Windows machine's and read plain, the OS line saying `(WSL1, <distro>)`; behind a VPN whose tunnel is the default route, the tunnel's address is recorded, and on Linux with `ip`, when the default route's interface name starts `tailscale`, `wg`, `tun`, `tap`, `utun` or `zt`, it reads `(on <iface>, a tunnel interface)`; on macOS, when the default route's interface is not read, the address of `en0` (else `en1`) is recorded and reads `(on en0, the default route was not read)`) and Wi-Fi name. The public IP is never read: `codeo-host.sh` calls no network service. A fact the host cannot supply reads `unknown: <reason>`, and a command that exits non-zero with output reads `unknown: <cmd> failed` (the Wi-Fi name and the engine are recorded only when the host reports them: on macOS the name comes from the Mac's Wi-Fi device and reads `unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)` when it is not given, and on Linux `unknown: neither iwgetid nor nmcli reported a network` says why a Wi-Fi name is missing when both tools are installed, and `unknown: nmcli reported no active Wi-Fi network` appears only when `iwgetid` is not installed and `nmcli` lists networks but none is active). The record is written once and never refreshed. A container that has none gets one the next time `codeo home` or `codeo shell` runs against it, marked `after_creation=yes` and shown by `/codeo:meta` under the heading `Host record, written after this container was created`, with a `Recorded by` row instead of `Created by`, with the image read by `docker inspect` (else `unknown: the image was not read from the container`) (`codeo issue <N>` stops at an existing container, so it writes none), and `--rebuild` of a container writes a normal one; a record a launcher wrote is never rewritten; a sandbox that has none gets one only from `codeo issue --sandbox`, and `shell` and `open` of a sandbox write nothing. A container VS Code starts runs nothing of codeo's on the host, so, when a launcher did not start it (`CODEO_CMD_MODE` unset) and it is not a sandbox (no `~/.codeo-sandbox` marker), its record is a placeholder that holds the capture time, with `container=` reading `unknown: not known inside the container (clone folder <name>)`, and every host fact reads `unknown`, with that reason; a container a launcher started that has no record gets none from the start script, and a launcher that later runs replaces the placeholder with the real record, late, from `codeo home` or `codeo shell`. `/codeo:meta` shows the record, in the home container, an issue container or a sandbox, with no lock needed. It is a snapshot of the host at creation (for a late record, when the record was written), so the host OS, the engine, the LAN IP and the Wi-Fi name are the facts most likely to have changed, and the table marks them with ⚠️. [.devcontainer/README.md](../.devcontainer/README.md) shows how it is captured.

Commit `.devcontainer/`, `.sbx/` and `.codeo/` to your base branch: `codeo issue <N>` downloads its scripts from there.

**The project's `codeo` command.** Once the files are on the base branch, install the project's own command on each host that runs `codeo issue <N>`, with `<owner>/<repo>` the repository and `<base>` its base branch (`baseBranch` in the config, default `main`):

```bash
mkdir -p ~/.local/bin ~/.local/share/man/man1 ~/.local/share/bash-completion/completions ~/.local/share/zsh/site-functions && curl -fsSL -o ~/.local/bin/codeo https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo && chmod +x ~/.local/bin/codeo && curl -fsSL -o ~/.local/share/man/man1/codeo.1 https://raw.githubusercontent.com/<owner>/<repo>/<base>/.devcontainer/codeo.1; ~/.local/bin/codeo completion bash > ~/.local/share/bash-completion/completions/codeo && ~/.local/bin/codeo completion zsh > ~/.local/share/zsh/site-functions/_codeo
```

The same line is in [.devcontainer/README.md](../.devcontainer/README.md#using-this-in-another-project), next to the one-`codeo`-per-machine condition above.

On the host the command also starts and finishes an issue in one step. `codeo go <N>` starts issue N from the home clone and opens its container, and `codeo done <N>` proves the issue finished and removes its container with the safe `codeo rm`, never `--force`. `codeo go` needs `claude` and `jq` on the host; `codeo done` needs `jq` and does not run `claude`. Both need a home clone (`CODEO_HOME_CLONE`, else the current directory when its role is `home`), and on macOS they stop first on a locked login keychain. `codeo --version` prints the command's version, and `codeo update` refreshes the command, its six scripts, its man page and its completions (`~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo`, which the install line also writes), and prints each file it downloads and installs and the version change. `codeo --help` and `codeo help <command>` (also `codeo <command> --help`) print help in seven sections (NAME, SYNOPSIS, DESCRIPTION, OPTIONS, EXIT STATUS, ENVIRONMENT and EXAMPLES) and exit 0; a bad or missing argument or an unknown command prints a short usage on stderr, followed by a `Try 'codeo <command> --help' for more information.` line naming the command's own help (`Try 'codeo --help'` when the command has no help page of its own: an unknown command, none, or `help`), runs nothing and exits 2. `man codeo` opens the manual page the install line puts in `~/.local/share/man/man1`; when `man` does not find it, that directory has to be on `MANPATH`, as `docs/quickstart.md` shows and [.devcontainer/README.md](../.devcontainer/README.md#installing-the-codeo-command) describes. [.devcontainer/README.md](../.devcontainer/README.md#starting-and-finishing-an-issue-with-one-command) has the steps. The headless run behind `go` has the reach of an unrestricted `Bash` on the host; the section says what that means.

A new repository has no branch ruleset, so the `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass` and `ruleset-branches` rows of `/codeo:doctor` show ❌ until the base branch has the rulesets (the checks `tests` and `qc-verdict`, or `ci.requiredChecks` listing your own, plus the review, force-push, deletion and bypass rules those rows name); `ruleset-claims` is ✅ with no rulesets, and `ruleset-tags` is ✅ `not checked` unless `plugin.repo` names this repository, where it shows ❌ until a tag ruleset protects the `v*` tags, and `plugin-allow` shows ❌ when the config pins the plugin and the default branch does not carry that config. On a host that has the project's toolchain and the plugins installed, the `ruleset*` rows and, in a pinned project, `plugin-allow` are the failures a fresh adoption is expected to show; a host without them also shows the `deps`, `superpowers` or `suites` check.
