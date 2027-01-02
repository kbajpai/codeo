# Updating, replacing and restoring codeo

This page covers what happens when you run the install command again: an update to a newer release, a downgrade, and what a replace does to codeo installs in other projects. The first install is in [Installing](installing.md).

## Updating

Run the install command again, with `--plugin-only` when you want the transcripts below. A project that adopted codeo always runs it with `--plugin-only`: a plain run also writes `~/.local/bin/codeo`, the path of that project's own `codeo` command, so it looks at that file first and, when it is not codeo's own, exits 1 with nothing fetched or written and the line `install: to install the plugins alone run install.sh --plugin-only; to replace that command with codeo's own run install.sh --replace-command` ([Installing](installing.md) has the check and both lines). `--replace-command` replaces that project's command with codeo's own and goes on; a machine with no command there, or with codeo's own, is unaffected by it. A plain run moves the host command as well as the plugins; `codeo update` moves the host command and its helpers only. With no `--version` it installs the latest release; if that differs from what you have, it removes the codeo marketplace, which uninstalls codeo at every scope on the machine, adds the marketplace back at the new tag, and installs codeo at the scope you asked for. A plain run installs it for you; a run with `--scope project` installs it for the project:

Every transcript on this page is the plugin half's output, what `install.sh --plugin-only` prints. A plain run prints `install: release v1.3.0` first, then one `install: wrote <path>` line for each host command file that changed, then the two lines that say how to put `~/.local/bin` on `PATH` (printed whenever it is not there, even when no file changed) and the line that says how to set the shell up (printed when the man page or a completion is written for the first time; an upgrade that rewrites them prints nothing), and then the plugin half's lines as shown here, without a second release line. Its summary line is `install: done - codeo command v1.3.0, codeo v1.3.0, user scope, superpowers 7.0.2`, with the versions of the run, and `install: restart any Claude Code sessions already open to load the plugins` follows it.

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

To install a release other than the latest, pass `--version` (as in [Installing](installing.md)). A run that asks for a different version than the one installed replaces it, so this is also how you go back to an older release. A plain run of a release before v1.0.12, which publishes no `codeo-host.sh`, is refused before anything is fetched, so a downgrade that far uses `--plugin-only --version <tag>`; [Installing](installing.md) has the refusal's text. Downgrading to `v1.0.13` prints:

```
install: release v1.0.13
install: superpowers already installed (user scope), left alone
✔ Successfully removed marketplace: codeo
Also uninstalled 1 plugin from this marketplace:
  codeo@codeo
The removal also deletes their saved options, secrets and data where it can.
To use a plugin again, add the marketplace back and reinstall the plugin.
install: codeo v1.0.14 -> v1.0.13 (user scope)
install: done - codeo v1.0.13, user scope, superpowers 7.0.2
install: restart any Claude Code sessions already open to load the plugins
```

superpowers is left alone by the installer when it is already installed. Update it with `claude plugin update superpowers@superpowers-marketplace`, then restart any Claude Code sessions already open.

## What a replace drops

One machine holds one codeo version, so a replace does not keep the other scopes' copies: removing the marketplace uninstalls codeo from every project and every local install on the machine, not only the one you ran the command in. The installer prints one line for each project install and each local install it dropped, with the command that restores it, and it leaves every project's `.claude/settings.json` and `.claude/settings.local.json` as they were, so `git status` stays clean. The project the command runs in is named too, when you ran a plain run inside it. A plain update run from your home folder, with codeo installed for two projects and locally for a third:

```
install: release v1.0.14
install: superpowers already installed (user scope), left alone
✔ Successfully removed marketplace: codeo
Also uninstalled 1 plugin from this marketplace:
  codeo@codeo
The removal also deletes their saved options, secrets and data where it can.
To use a plugin again, add the marketplace back and reinstall the plugin.
install: codeo v1.0.13 -> v1.0.14 (user scope)
install: codeo is no longer installed for /home/you/app (project scope, v1.0.13); its .claude/settings.json was not changed; run claude plugin install codeo@codeo --scope project there to restore it
install: codeo is no longer installed for /home/you/api (project scope, v1.0.13); its .claude/settings.json was not changed; run claude plugin install codeo@codeo --scope project there to restore it
install: codeo is no longer installed for /home/you/loc (local scope, v1.0.13); its .claude/settings.local.json was not changed; run claude plugin install codeo@codeo --scope local there to restore it
install: done - codeo v1.0.14, user scope, superpowers 7.0.2
install: restart any Claude Code sessions already open to load the plugins
```

## Restoring a project or local install

`claude plugin list` shows the machine afterwards: codeo is installed for you at the new release and for no project. To restore a project, run the printed command in that project. For a project-scope install it is `claude plugin install codeo@codeo --scope project`, which installs the release the machine now has, changes no file (the project's committed `ref` stays as the team had it, so `git status` stays clean) and cannot start another replace:

```
$ cd /home/you/app
$ claude plugin install codeo@codeo --scope project
Installing plugin "codeo@codeo"...✔ Successfully installed plugin: codeo@codeo (scope: project)
```

A local install is restored the same way with `--scope local`:

```
$ cd /home/you/loc
$ claude plugin install codeo@codeo --scope local
Installing plugin "codeo@codeo"...✔ Successfully installed plugin: codeo@codeo (scope: local)
```

`claude plugin list` then shows the install again, with its scope and the machine's version. The restore does not move the project's pin. To move it, edit `ref` in the project's `.claude/settings.json` and commit it, as *Moving a project's pin* below describes; `install.sh --scope project` run in a restored project changes nothing, because its install is already at the machine's version. A `--scope project` run rewrites the project's `ref` only when it installs or replaces codeo at project scope (the project has no install, or the machine's codeo is at another release). That run also reinstalls a user-scope copy that existed at the same release and names every other project it dropped:

```
install: release v1.0.14
install: superpowers already installed (project scope), left alone
✔ Successfully removed marketplace: codeo
Also uninstalled 1 plugin from this marketplace:
  codeo@codeo
The removal also deletes their saved options, secrets and data where it can.
To use a plugin again, add the marketplace back and reinstall the plugin.
install: codeo v1.0.13 -> v1.0.14 (project scope)
install: your user-scope codeo moved to v1.0.14 too: one machine holds one codeo version
install: codeo is no longer installed for /home/you/api (project scope, v1.0.13); its .claude/settings.json was not changed; run claude plugin install codeo@codeo --scope project there to restore it
install: done - codeo v1.0.14, project scope, superpowers 7.0.2
install: restart any Claude Code sessions already open to load the plugins
```

## When an update fails

The marketplace is removed before the new one is added, so if a step fails in between (the network drops, say), codeo is left uninstalled. The installer then prints the dropped-install lines, if any, and ends with `install: codeo is no longer installed: <the last line claude printed>; run this again`; running the same command again finishes the job, and the restore commands apply once it has finished, because they need the codeo marketplace. When a `--scope project` update that removed a user-scope copy fails, the line ends `run this again with --scope project, then once without --scope to restore your user-scope copy`. When one scope was reinstalled and the other was not, it prints `install: codeo v1.0.14 is installed at project scope but not at user scope: <the last line claude printed>; run this again with --scope user`. A user-scope copy that was disabled comes back enabled, and the line says so: `install: codeo v1.0.13 -> v1.0.14 (user scope) (it was disabled; it is enabled now)`.

A plain update run from your home folder that fails at the add step, with codeo installed for two projects and locally for a third, prints the dropped installs before the error:

```
install: release v1.0.14
install: superpowers already installed (user scope), left alone
✔ Successfully removed marketplace: codeo
Also uninstalled 1 plugin from this marketplace:
  codeo@codeo
The removal also deletes their saved options, secrets and data where it can.
To use a plugin again, add the marketplace back and reinstall the plugin.
install: codeo is no longer installed for /home/you/app (project scope, v1.0.13); its .claude/settings.json was not changed; run claude plugin install codeo@codeo --scope project there to restore it
install: codeo is no longer installed for /home/you/api (project scope, v1.0.13); its .claude/settings.json was not changed; run claude plugin install codeo@codeo --scope project there to restore it
install: codeo is no longer installed for /home/you/loc (local scope, v1.0.13); its .claude/settings.local.json was not changed; run claude plugin install codeo@codeo --scope local there to restore it
install: codeo is no longer installed: Error: network unreachable; run this again
```

Before you run the install command, read [`CHANGELOG.md`](../CHANGELOG.md) for every release between yours and the new one. Each entry opens with three lines: `Config schema` (a project's `.codeo/config.json` must not be newer than the plugin understands), `Shared state` (what the plugin keeps on GitHub or in `.codeo/` that changed) and `Safe to bump mid-workflow` (`yes`, or what to finish first). Projects whose install the update drops are named in its output (see *What a replace drops*).

## Version skew

When a teammate runs a newer codeo than yours, the lock (its `codeo:` line) or the `## Log` lines they wrote carry its version, and a step that reaches `lock.sh verify` stops with one line:

```
codeo: #12 was last written by codeo 1.0.15, this is codeo 1.0.14; update this codeo to 1.0.15 or newer (docs/updating.md)
```

The same skew shows in a project's container files. A managed container script that carries a later revision than the pinned plugin's template is reported by `/codeo:doctor` as a note, not a failure, and `scripts/containers.sh --force` refuses to overwrite it. The fix is a newer `plugin.ref` and the matching plugin, never `--force`; `--allow-downgrade` exists for the rare case of a deliberate downgrade.

The skew runs the other way after a project moves to a release whose templates changed: its container files carry no stamp or an older one. Run `bash <plugin>/scripts/containers.sh --check` there (files from before the stamp show `older`), then `bash <plugin>/scripts/containers.sh --force` to refresh the managed files, commit and push them to the base branch, run `codeo update` on the host (it downloads the launcher from the base branch, and the rebuild runs that copy, which is the one that writes the image's Dockerfile hash), then `codeo home --rebuild` or `codeo issue <N> --container --rebuild` so the image check can verify the rebuilt image. `--force` leaves the seed files alone, so it does not refresh the overlays under `.codeo/overlays/` (`init.md`, `cleanup.md` and `close.md` are all seeds) or the `openssh-client` line of the Dockerfile; [Managed and seed files](container-templates.md#managed-and-seed-files) says how to bring a seed up to date.

Only two things are read: the lock's `codeo:` line, and the `cost: codeo <version>` of the bullets under `## Log` in each file of `.codeo/<N>/` (or `.codeo/done/<N>/` once `/codeo:close` has archived the dossier), each file on its own and outside code fences. Text elsewhere in a dossier that looks like a stamp does not count. A stamp that is not `X.Y.Z` cannot be compared, so the step stops with `codeo: #<N> has a codeo version stamp this codeo cannot read (<stamp>); update this codeo (docs/updating.md)` instead. `--override` does not lift either. Update this codeo to the version the line names or newer, with the install command above (`--version` and that tag, or none for the latest), restart every open Claude Code session, and run the step again. If that version is newer than the project's `plugin.ref`, move the pin forward too (`plugin.ref` in `.codeo/config.json` and `ref` under `extraKnownMarketplaces.codeo.source` in `.claude/settings.json`, then commit), because `/codeo:doctor`'s `plugin-pin` check fails any difference from `plugin.ref`. Installing the pinned release when it is older than the stamp does not lift the refusal. For a stamp that is not `X.Y.Z`, no codeo can read it, so updating does not lift the refusal: correct the stamp in the lock (`.codeo/active`) or in the `## Log` line the refusal's `<stamp>` came from. A codeo from before the stamp existed cannot print the line, so the first release that prints it is the oldest that can protect a workflow.

## Updating superpowers

superpowers is left alone by the installer when it is already installed. Update it with:

```
$ claude plugin update superpowers@superpowers-marketplace
Checking for updates for plugin "superpowers@superpowers-marketplace"…
✔ superpowers is already at the latest version (7.0.2).
```

Afterwards, restart every open Claude Code session, so it loads the updated plugin.

## Updating under agy

The install command updates `agy`'s codeo as well: it picks every CLI that already has codeo, and `--engine agy` names `agy` alone ([which engine](installing.md#the-engine-claude-or-agy)). It clones the release tag and installs it over the installed codeo, never uninstalling first, so a failed fetch or install keeps the version you have. Restart any `agy` sessions already open.

`agy` keeps one plugin folder, `~/.gemini/config/plugins`, with no scopes. In the dev containers `~/.gemini` is one volume per owner, so every container of that owner shares one codeo. A project's pin (`plugin.repo`, `plugin.ref` and `plugin.sha` in `.codeo/config.json`) is installed, a downgrade included, when its start script runs under `agy` (when the container is created, and on `codeo home`), not on every `codeo shell`, so the pin installed last wins. `/codeo:doctor`'s `plugin-pin` check fails when the installed version differs from the pin; in a container, `CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh` installs this project's pin again. The refusals that apply to a Claude Code install (`plugin.allow`, a tag that is not `vN.N.N`, a `plugin.sha` that does not match) apply to `agy` too.

superpowers in `agy` is left alone by the installer and by `plugins.sh` when it is already installed. Update it with `agy plugin install https://github.com/obra/superpowers`, which installs over the installed copy, then restart any `agy` sessions already open.

A project that already has codeo's container files needs them refreshed to get `agy` support: move `plugin.ref` to a release that has it, then run `bash <plugin>/scripts/containers.sh --force`, commit and push, run `codeo update` and rebuild, as [Version skew](#version-skew) describes. `devcontainer.json` is a seed that `--force` leaves alone, so add `remoteEnv.CODEO_HOST_MODE` to it by hand.

## Updating the codeo host command

A project with containers also runs `codeo update` on the host after a plugin update. In codeo's own repository it downloads the highest release tag (`vX.Y.Z`, never `main`), or the release `--version <tag>` names (`v1.0.13` or `1.0.13`); the command of any other project downloads from that project's base branch, looks up no tag and refuses `--version` (exit 2). Host helper scripts are release-bundled and shared across all registered projects (parameterized by `CODEO_PROJECT_CODENAME`, `CODEO_BASE_BRANCH`, and `CODEO_REPO_URL`); `codeo` never downloads or executes per-project host scripts from external project repositories. `codeo update` installs `codeo`, its seven helper scripts (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh`, `codeo-pool.sh` and `codeo-worktree.sh`) and its man page `codeo.1`, verifying every file against `SHA256SUMS`. See [.devcontainer/README.md](../.devcontainer/README.md) for the full reference. `codeo update --version <tag>` for a release that predates `codeo-serve.sh`, `codeo-pool.sh` or `codeo-worktree.sh` keeps the installed copy of that script and says so; see below.

A host in the pool of hosts that starts issue containers ([A pool of hosts](../.devcontainer/README.md#a-pool-of-hosts)) runs `codeo update` before `codeo serve add` enrols it: `add` asks the host's own `codeo` to authorize the key, and a `codeo` that predates the pool does not know that verb.

```mermaid
flowchart TD
    A["codeo update or --check"] --> B{"CODEO_RAW_URL set?"}
    B -- yes --> N1["note: not verified; SHA256SUMS is not fetched"]
    B -- no --> T{"token held?<br/>GH_TOKEN, GITHUB_TOKEN, gh auth token --hostname github.com"}
    T -- no --> C["fetch SHA256SUMS from raw.githubusercontent.com: status and curl exit"]
    T -- yes --> C2["fetch SHA256SUMS through the GitHub API, token on curl's stdin"]
    C2 -- "404 in a release" --> X2["refuse: a token without access also gives 404; CODEO_NO_GH_AUTH=1 uses the public URL; nothing changed, exit 1"]
    C2 -- "404 in an adopted project" --> N2
    C2 -- "200" --> L
    C2 -- "other status, timeout, curl error" --> R
    C -- "200" --> L["load the sums; verify every file"]
    C -- "404" --> N2["note: the release publishes none; silent for an adopted project"]
    C -- "other status, timeout, curl error" --> R["refuse: could not fetch SHA256SUMS; nothing changed, exit 1"]
    N1 --> D["download the eight files"]
    N2 --> D
    L -- "hash mismatch or file not listed" --> X["hash mismatch or file not listed: refuse, exit 1"]
    L --> D
    D --> E{"any file differs, or is not executable?"}
    E -- yes --> F["--check: list Would get lines, exit 100; update: swap all, exit 130 on an interrupt"]
    E -- no --> G{"--check?"}
    G -- no --> H["write missing or stale completions"]
    G -- yes --> I{"completion missing or stale?"}
    I -- yes --> J["Would install ... completion, exit 100"]
    I -- no --> K["already the newest version, exit 0"]
```

Run it with no arguments and it prints one line per file, in the order `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh`, `codeo-pool.sh`, `codeo` and `codeo.1`: `Get:<N>` for a file it writes, with its size, and `Hit:<N>` for one that is already identical, which it does not write again. Then `Fetched` counts the `Get` files, and the last line is the version change:

```
$ codeo update
Get:1 codeo-container.sh [43.4 kB]
Get:2 codeo-sandbox.sh [33.0 kB]
Hit:3 codeo-host.sh
Get:4 codeo-track.sh [26.8 kB]
Get:5 codeo-serve.sh [48.1 kB]
Get:6 codeo-pool.sh [32.9 kB]
Get:7 codeo [149.5 kB]
Get:8 codeo.1 [19.0 kB]
Fetched 7 files (352.7 kB) in 2s
codeo v1.0.13 → v1.0.14
```

When every file is already identical it prints one line, plus `installing <shell> completion` and `installed <shell> completion` lines when a completion file is missing or differs, plus the plugin line when it applies, and exits 0:

```
$ codeo update
codeo is already the newest version (v1.0.14).
```

When the version is the same but a file differs, the last line is `codeo v1.0.14 (files refreshed)`. A completion file that is missing or differs from what the new `codeo` prints is written even then, with `installing bash completion` and `installed bash completion` lines (zsh likewise) after the version line and before the plugin line; an identical one is left alone and not named. In codeo's own repository, a host that was installed from `main` and is ahead of the highest release is moved back to that release, as `--version` would; an adopted project has no releases, so it follows its base branch and has no host ahead of anything.

`codeo update --check` (`--dry-run` is the same option) downloads and verifies the same way, lists what would change, and writes nothing: no installed file, no `$CODEO_HOME` (`~/.local/share/codeo`, or existing `~/codeo`) and no man directory is created or touched. When the eight files are identical it also compares the two completion files with what the installed `codeo` (identical to the release's) prints, and lists `Would install <shell> completion` for each that is missing or differs; it compares them only when the eight files are identical, because only then is the installed `codeo` the release's. It exits 100 when an update would change anything (a newer release, the same version with a differing file, a missing or differing completion, or, in codeo's own repository, a host ahead of the latest release, which update moves back) and 0 when nothing differs, so a script can test for it:

```
$ codeo update --check
Would get:1 codeo-container.sh [43.4 kB]
Would get:2 codeo-sandbox.sh [33.0 kB]
Hit:3 codeo-host.sh
Would get:4 codeo-track.sh [26.8 kB]
Would get:5 codeo-serve.sh [48.1 kB]
Would get:6 codeo-pool.sh [32.9 kB]
Would get:7 codeo [149.5 kB]
Would get:8 codeo.1 [19.0 kB]
Would fetch 7 files (352.7 kB)
codeo v1.0.13 → v1.0.14
7 files would change; run codeo update
$ echo $?
100
```

If you run the host service with a `CODEO_HOME`, `CODEO_SERVE_HOME`, or custom `XDG_DATA_HOME` other than the standard defaults (`~/.local/share/codeo` and legacy `~/codeo`), new installs name the key volume `codeo-serve-<owner>-<8 hex>` instead of `codeo-serve-<owner>` (for another project, `<codename>-serve-<owner>-<8 hex>`). Upgraded controllers with an existing `codeo-serve-<owner>` volume keep working automatically after verifying its public key matches your `codeo-serve` entry in `authorized_keys` (`codeo serve check`, `codeo serve hosts`, and home container launches fall back to the verified legacy volume). Re-running `codeo serve install` migrates the existing key non-destructively into the new hashed volume without invalidating enrolled pool workers; once migrated and no container uses the old volume, `docker volume rm codeo-serve-<owner>` cleans it up. Both `~/.local/share/codeo` and an existing `~/codeo` keep the unsuffixed volume.

`codeo update --version <tag>` for a tag older than the host service or the pool, which has no `codeo-serve.sh` or `codeo-pool.sh` (a `404` for either), does not fail: it prints `codeo: <script> is not in <tag>; the installed one is kept` for each and keeps the installed copy, and the file is left out of the `Get`, `Hit` and `Fetched` counts; any other failure to download them still ends with `nothing changed`.

`-q` (`--quiet`) prints only errors. The notes are silenced too, the completion notes (`the <shell> completion was not updated`, `HOME is not set; the bash and zsh completions were not updated`) among them, so a successful standalone run prints nothing; errors still print, and the exit status is unchanged. On a pool controller, a worker's failed-step `codeo:` notes still print on stderr after a successful update, and a run started by a pool controller on a worker still prints the notes for failed steps ([Updating a pool](#updating-a-pool)). `--color=auto|always|never` colours the `Get`, `Hit` and version lines: `auto`, the default, colours a terminal and not a pipe, and `NO_COLOR` set to anything turns `auto` off. The progress is plain lines even on a terminal.

Every release publishes a `SHA256SUMS` beside its files, and `update` checks each download against it (including `install.sh` during host plugin sync). A hash that does not match, or a file the sums do not list, is refused with one `codeo:` line and exit 1, and nothing is installed. For releases `v1.0.12` and later, a `404` for `SHA256SUMS` is also refused with exit 1 and `nothing changed` (an adopted project that downloads from its base branch has no release to publish one, so its 404 stays silent; an explicit pre-`v1.0.12` release prints one `codeo: note: this release publishes no SHA256SUMS; the downloads were not verified` line on stderr). A `SHA256SUMS` that an adopted project does serve is enforced the same way. Any other status, a timeout or any other failure to fetch it is refused with `codeo: could not fetch SHA256SUMS: <reason>; nothing changed` and exit 1, and nothing is installed. The reason is `HTTP 500`, `timed out` or `curl exit N`, and `--check` refuses the same way, because a sums file that cannot be told from a missing one must not turn verification off. With a token held (`GH_TOKEN`, then `GITHUB_TOKEN`, then `gh auth token --hostname github.com`), every file, `SHA256SUMS` included, comes from the GitHub API instead and git resolves releases under a scoped `GIT_CONFIG_*` credential helper (needs git 2.31 or later; on older git, run `gh auth setup-git` first), so a private repository updates; there a `404` for `SHA256SUMS` in a release is refused with `codeo: could not fetch SHA256SUMS: HTTP 404 (a token without access to <owner>/<repo> also gives 404; set CODEO_NO_GH_AUTH=1 to use the public URL); nothing changed` and exit 1, because a token without access to the repository also gets 404 and verification must not turn off silently. A project that downloads from its base branch keeps its silent 404. `CODEO_NO_GH_AUTH=1` makes every codeo command that talks to GitHub, `update` included, ignore every token source (`GH_TOKEN`, `GITHUB_TOKEN` and `gh auth token`), so the public URLs are used (releases `v1.0.12` and later still require `SHA256SUMS`; a private repository then fails, since no token is sent). It is an environment variable only, with no `.codeo/config.json` key. A token GitHub rejects (HTTP 401 or 403) is skipped for that file and the public URL is tried once; a private repository then still fails, with a hint at the token, for a file that is required or that `SHA256SUMS` lists; an optional file the release does not list is skipped, as without a token. In a project that downloads from its base branch, a rejected token whose public retry finds no `SHA256SUMS` goes on as with no token: the update continues silently and unverified. With `CODEO_RAW_URL` set, the token is never sent, `SHA256SUMS` is not fetched and `update` prints one `codeo: note: CODEO_RAW_URL is set; the downloads were not verified` line (none under `-q`).

Every file download `codeo` makes waits at most 10 seconds to connect and 60 seconds in all. A `codeo update` that cannot reach the network changes nothing, and the run ends with one `codeo:` line and exit 1. In codeo's own repository the first failure is reading the releases, which gives up after 20 seconds under `timeout`, or `gtimeout` when `timeout` is absent (with neither it is not bounded) (`codeo: cannot read the releases: check the network and try again`); in an adopted project it is the `SHA256SUMS` fetch (`could not fetch SHA256SUMS: timed out`, `curl exit N` or `HTTP N`); `codeo: could not download <url>; nothing changed` is for a later file that fails.

The install is all or nothing. The files are downloaded and checked into a temporary directory first, and a failed download, check or verification removes it and changes nothing. Only then are the files moved over the installed ones, `codeo` last; a move that fails puts the files already moved back, so nothing changes, and only when a file cannot be put back does the error name which files are new and which are still old (running `codeo update` again then finishes the job). An interrupt (Ctrl-C or SIGTERM) during the install, including inside a move, restores everything, prints `codeo: interrupted; nothing was changed` and exits 130 (143 for SIGTERM); an interrupt before the install exits the same way with nothing installed and no message, and one after it (while the completions are written or the plugin line is printed) exits the same way and keeps the new files. The man page is the one part whose own problems do not fail the update: a page that cannot be downloaded, is not a man page, a `HOME` that is not set, or an install into `~/.local/share/man/man1` that fails prints one `codeo: note: <what>; the man page was not updated` line on stderr and the update goes on, but a page whose hash does not match `SHA256SUMS`, or that the sums omit, is refused like any other file. `codeo update` also writes the two completion files, `~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo`, by running the newly installed `codeo` (`codeo completion bash` and `codeo completion zsh`), when a file is missing or differs from what it prints, and each one it writes is announced by `installing <shell> completion` and `installed <shell> completion` lines on stdout (none under `-q`); a problem with one is one `codeo: note: ...; the <shell> completion was not updated` line on stderr and the update goes on, and `--check` writes neither (its notes say `would not be updated`). A missing completion is restored by running `codeo update` again. An installed `codeo` that predates the man page does not fetch it during that update; the new `codeo` it leaves behind carries a copy of the page, and the first `codeo` command you run afterwards (any command except `update`) writes it to `~/.local/share/man/man1/codeo.1` when nothing is there, without a message and without touching a page that exists. So one `codeo update` is enough.

Unless `--cli-only` is passed, `codeo update` also acts as a single-command host updater: for each of Claude Code and `agy` that is installed on the host and already has codeo at a different version than the target release, it updates the host plugin to the matching tag (reminding you to restart open sessions) and skips quietly when the CLI or the plugin is absent; it safely fast-forwards a clean running home container or `CODEO_HOME_CLONE` checkout (unless `CODEO_HOME_SYNC=off`); and it prints a concise drift hint when the running home container's image needs `codeo home --rebuild`. Pool workers are covered in [Updating a pool](#updating-a-pool). A failure in any optional post-CLI step prints one warning and never rolls back a succeeded CLI update. Under `--check` (`--dry-run`), these checks stay read-only and exit `100` whenever the CLI, completions, host plugin, home checkout, or a pool worker would change.

When the installed plugin's version (e.g. under `--cli-only`) or the project's `plugin.ref` still differs from the host command's new version, `update` ends with one line when it runs from a project, and `--check` prints it too. The plugin's version comes from the plugin registry (`installed_plugins.json` under `$CLAUDE_CONFIG_DIR`, else `~/.claude`) or from `$CODEO_ROOT`, never from a script of the project: `update` runs nothing that lives under the current directory, and only tests that `.devcontainer/scripts/codeo-root.sh` exists to know it is in a codeo project. The line reads:

```
codeo: this host command is v1.0.14, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md
```

Move the plugin and the pin with the install command and [Moving a project's pin](#moving-a-projects-pin). `CODEO_RAW_URL` names the whole base the eight files are fetched from, so no release is looked up, the files are fetched without the token, `SHA256SUMS` is not checked, and `--version` with it is a usage error; `CODEO_REPO_URL` names the git repository the release tags are read from, and the files come from `kbajpai/codeo` at that tag.

### Updating a pool

On a [pool](../.devcontainer/README.md#a-pool-of-hosts) controller, a plain `codeo update` updates the controller and then every worker in `pool.conf` to the same release, one at a time, in file order. This needs codeo's own command: the command of an adopted project has no release to pass on. For each worker the controller uses your own SSH login (`BatchMode`, no agent forwarding) and runs the worker's own `codeo update --version <tag> -q`, with `--cli-only` or `--check` when you gave it. Each worker downloads and verifies its own files with its own GitHub token; the controller sends no file and no token, so each worker needs its own network access and, for a private repository, its own sign-in.

The controller reads each worker's version first. A worker on codeo v1.9.x or v1.10.x is sent `codeo --project codeo update …`, because those releases choose a project before `update`. A worker needs codeo v1.1.0 or later: an older one takes no options on `update`, so it is reported as failed. `--cli-only` needs a worker on v1.6.0 or later: an older one is sent nothing and is reported as failed.

```mermaid
sequenceDiagram
    participant C as controller
    participant W as worker (each, in pool.conf order)
    C->>C: validate --host (before any fetch or SSH)
    C->>C: own update or --check, to <tag>
    C->>W: codeo serve env (--check: read serve.conf)
    C->>W: codeo --version
    alt --cli-only and the worker is older than v1.6.0
        C->>C: failed, nothing sent
    else the worker is on v1.9.x or v1.10.x
        C->>W: codeo --project codeo update --version <tag> -q [--cli-only] [--check]
        W-->>C: exit 0 / 100 / failure
    else any other release
        C->>W: codeo update --version <tag> -q [--cli-only] [--check]
        W-->>C: exit 0 / 100 / failure
    end
    opt exit 0, without --check
        W-->>C: codeo --version after the update (same ssh call)
        alt that version is not <tag>
            C->>C: failed
        end
    end
    C->>C: one line per worker, summary, exit status
```

The worker's `codeo` is found as a file, so a shell function or alias of that name is passed over: the first one in the `path=` directories of its `serve.conf`, then on its login `PATH`, then in `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`. It runs with those last three directories ahead of the login `PATH`, and the `path=` directories ahead of them.

Without `--check`, the controller reads the worker's version again after the update, and counts the worker `updated` or unchanged only when it is the requested release. Otherwise the worker fails, with `its codeo is v<x> after the update, not <tag>` or `could not read its version after the update`, and the run exits 1. `codeo update` cannot install a release older than v1.0.12, which has no `codeo-host.sh`, so a worker sent to one with `--host` keeps its `codeo` and is reported as `failed: codeo update exited 1`.

Each worker gets one line, `w1: codeo v1.14.1 → v1.15.0` or `w2: v1.15.0, no version change`, and with more than one worker a summary follows (`2 workers: 1 updated, 1 unchanged`, when any worker failed, the whole summary line, ending `; failed: <names>`, goes to stderr, under `-q` too). A worker that fails prints `<name>: failed: <reason>` on stderr, under `-q` too; the other workers are still updated and the run exits 1. The reason is `could not connect`, `codeo not found on its PATH`, `timed out after 300 s`, `connection lost; the update may still be running` (`connection lost` under `--check`), `codeo --version exited <N>`, `codeo update exited <N>`, `its codeo is v<x> after the update, not <tag>`, `could not read its version after the update`, or, for `--cli-only`, that its codeo has no such option. A worker's own error output follows its line on stderr, after a success too; under `-q` only its `codeo:` lines follow a success, and none under `--check`. A controller with workers and no `ssh` program says so and exits 1.

A failed home checkout sync, completion, man page or host plugin update, a home checkout left unsynced (`home: not synced:`), a running home container whose login `gh` cannot resolve, or a missing or unusable `CODEO_HOME_CLONE`, leaves the worker counted as it was, and its `codeo: note:` line follows the worker's line on stderr, under `-q` too. Some plugin failures make the worker's own `codeo update` exit 1, so the worker is reported as `failed: codeo update exited 1`: a failed plugin update on a worker with codeo installed in both Claude Code and `agy`, and an `install.sh` that cannot be verified.

The notes come from the `codeo` that was installed on the worker before the update. The update that installs a new `codeo` on the controller likewise still updates the workers with the controller's old code; run `codeo update` (or `codeo update --host <name>`) again to use the new code. A worker on v1.15.0 or older can therefore run that update without reporting, under `-q`, a failed home checkout, completion or man page step; one older than v1.15.0 does not report a plugin failure that leaves its exit status 0 either. Once the worker is on a newer release, `codeo update --host <name>` shows them; on a rerun, a worker moved to v1.15.0 shows only a failed plugin update, and one moved to an older release shows only a plugin failure that makes its `codeo update` exit 1, as `failed: codeo update exited 1`. A rerun does not show a `plugins.sh did not finish` line: on any version only the run that fast-forwards the checkout prints it. The line names the command to run and, in parentheses, the home checkout or container; run that command inside the worker's home container.

A plain update or `--check` on a controller, in codeo's own repository, counts an invalid `pool.conf` line as a failed worker: it prints `codeo: pool.conf line 3 (w3): invalid, worker not updated` (`not checked` under `--check`) on stderr, under `-q` too, names it `line 3` in the summary and exits 1. A `pool.conf` that cannot be read exits 1 the same way. Both still exit 1 when nothing is sent to any worker, with `CODEO_RAW_URL` set or no `ssh` program. With `CODEO_RAW_URL` set, an adopted project's controller counts them too.

Every worker `ssh` gives up connecting after 5 seconds and sends keepalives (`ServerAliveInterval=30`, `ServerAliveCountMax=3`), so a connection that goes silent ends after about 90 seconds. Each command of a worker update is also limited to 300 seconds on every controller, with or without `timeout` or `gtimeout`. The limit stops only the controller's `ssh`: the worker's update may still be running, so wait before you run it again.

`codeo update --check` checks the workers too and installs nothing on any machine. Each worker's own `codeo update --check` downloads into a temporary directory that it removes. The controller reads the worker's `serve.conf` with a shell command of its own, because `codeo serve env` can create the worker's home directory and download helper scripts. The check refreshes no git index on the machine it runs on, on the host or in its home container: every git status it runs takes no optional lock. Each worker runs its own installed `codeo`, so a worker on v1.15.0 or older may still refresh the index of its home container's checkout. A worker that would change prints `<name>: codeo v<old> → v<new> (would update)`, or `<name>: v<new>, files, plugin or home checkout would change`, one that would not prints `<name>: already v<new>`, and the summary reads `1 of 2 workers would change`. The run exits 100 when something would change. A failed worker exits 1, which beats 100.

`--host <name>` updates one machine:

- `codeo update --host local` updates only this host. On a controller it then names the workers that run another version, without updating them (not under `-q`).
- `codeo update --host <worker>` updates only that worker, to the release `--version` names, else to the controller's own version. The controller downloads nothing. It is refused, with exit 1 and nothing changed, on a host that is not a controller, for a name `pool.conf` does not list, with `CODEO_RAW_URL` set, and by the command of an adopted project.

With `CODEO_RAW_URL` set, a plain update leaves the workers alone and prints a note (none under `-q`).

Some runs update no worker and, unless `-q` is given, name those on another version: a host with a `pool.conf` but no role, a controller under `--host local`, and the controller of an adopted project after a plain update without `CODEO_RAW_URL` (under `--check` it says nothing about workers). With `CODEO_RAW_URL` set, that controller prints the note above instead, under `--check` too. The line is `codeo: pool worker(s) on another version than v1.0.14: w1 (v1.0.13); run codeo update on each`; on a controller in codeo's own repository without `CODEO_RAW_URL` it ends `run codeo update --host <name> to update one`. That check reads a worker's `codeo` from its login `PATH` and the install directories (`~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`), without the `path=` directories, so a worker that has one `codeo` in a `path=` directory and another outside them can be named after a pool update brought the first to the release. Each worker gets 20 seconds to report its version. One that does not, and an invalid `pool.conf` line, get a note that leaves the exit status alone.

## Moving a project's pin

A project's pin is `plugin.ref` and `plugin.sha` in `.codeo/config.json` and `ref` under `extraKnownMarketplaces.codeo.source` in `.claude/settings.json`: edit them to the new tag and commit SHA (`git ls-remote https://github.com/<repo> refs/tags/<tag> refs/tags/<tag>^{}`, using the peeled `<tag>^{}` commit SHA when the tag is annotated), commit them to the base branch, and a teammate who trusts the folder gets the new release. `plugin.sha` is required whenever `plugin.ref` is set. To move your own copy to the same release, run the install command with `--version` and that tag, then restart every open Claude Code session.
