# Updating, replacing and restoring codeo

This page covers what happens when you run the install command again: an update to a newer release, a downgrade, and what a replace does to codeo installs in other projects. The first install is in [Installing](installing.md).

## Updating

Run the install command again. With no `--version` it installs the latest release; if that differs from what you have, it removes the codeo marketplace, which uninstalls codeo at every scope on the machine, adds the marketplace back at the new tag, and installs codeo at the scope you asked for. A plain run installs it for you; a run with `--scope project` installs it for the project:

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

To install a release other than the latest, pass `--version` (as in [Installing](installing.md)). A run that asks for a different version than the one installed replaces it, so this is also how you go back to an older release. Downgrading to `v1.0.13` prints:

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

Only two things are read: the lock's `codeo:` line, and the `cost: codeo <version>` of the bullets under `## Log` in each file of `.codeo/<N>/` (or `.codeo/done/<N>/` once `/codeo:close` has archived the dossier), each file on its own and outside code fences. Text elsewhere in a dossier that looks like a stamp does not count. A stamp that is not `X.Y.Z` cannot be compared, so the step stops with `codeo: #<N> has a codeo version stamp this codeo cannot read (<stamp>); update this codeo (docs/updating.md)` instead. `--override` does not lift either. Update this codeo to the version the line names or newer, with the install command above (`--version` and that tag, or none for the latest), restart every open Claude Code session, and run the step again. If that version is newer than the project's `plugin.ref`, move the pin forward too (`plugin.ref` in `.codeo/config.json` and `ref` under `extraKnownMarketplaces.codeo.source` in `.claude/settings.json`, then commit), because `/codeo:doctor`'s `plugin-pin` check fails any difference from `plugin.ref`. Installing the pinned release when it is older than the stamp does not lift the refusal. For a stamp that is not `X.Y.Z`, no codeo can read it, so updating does not lift the refusal: correct the stamp in the lock (`.codeo/active`) or in the `## Log` line the refusal's `<stamp>` came from. A codeo from before the stamp existed cannot print the line, so the first release that prints it is the oldest that can protect a workflow.

## Updating superpowers

superpowers is left alone by the installer when it is already installed. Update it with:

```
$ claude plugin update superpowers@superpowers-marketplace
Checking for updates for plugin "superpowers@superpowers-marketplace"…
✔ superpowers is already at the latest version (7.0.2).
```

Afterwards, restart every open Claude Code session, so it loads the updated plugin.

## Updating the codeo host command

A project with containers also runs `codeo update` on the host after a plugin update. It downloads the five host scripts (`codeo` itself, `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh` and `codeo-track.sh`) and then its man page `codeo.1`, printing `downloading <name>` and `downloaded <name>` for each script. A script that fails to download or is not a script changes nothing. The man page and the completions cannot fail the update: a man page that cannot be downloaded or is not a man page, a `HOME` that is not set, or an install into `~/.local/share/man/man1` that fails prints one `codeo: note: <what>; the man page was not updated` line on stderr and the update goes on. After the man page, `codeo update` also writes the two completion files, `~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo`, by running the newly installed `codeo` (`codeo completion bash` and `codeo completion zsh`); a problem with one is one note on stderr and the update goes on. When the man page was installed, its own four lines (`downloading codeo.1`, `downloaded codeo.1`, `installing codeo.1` and `installed codeo.1`) are printed after `codeo-track.sh`, and the last line is `updated codeo, its four scripts and its man page`. Between `installed codeo` and the last line, `codeo update` prints `installing bash completion` and `installed bash completion`, then `installing zsh completion` and `installed zsh completion`, each `installing` line followed by its `installed` line once the file is written (a completion that cannot be installed prints `installing` or nothing, and then its note on stderr). When the man page was not installed, those four `codeo.1` lines are not printed and the last line is `updated codeo and its four scripts`. See [.devcontainer/README.md](../.devcontainer/README.md). An installed `codeo` that predates the man page does not fetch it during that update; the new `codeo` it leaves behind carries a copy of the page, and the first `codeo` command you run afterwards (any command except `update`) writes it to `~/.local/share/man/man1/codeo.1` when nothing is there, without a message and without touching a page that exists. One that predates the completions does not write them either, so run `codeo update` again to install them.

## Moving a project's pin

A project's pin is `plugin.ref` in `.codeo/config.json` and `ref` under `extraKnownMarketplaces.codeo.source` in `.claude/settings.json`: edit both to the new tag, commit them, and a teammate who trusts the folder gets the new release. `plugin.sha`, when set, moves with `plugin.ref`: change it to the commit the new tag resolves to (`git ls-remote https://github.com/<repo> refs/tags/<tag>`, and the peeled `<tag>^{}` line when the tag is annotated), or remove it. To move your own copy to the same release, run the install command with `--version` and that tag, then restart every open Claude Code session.
