# Uninstalling

How to remove codeo, for you or for a project, and what stays behind.

[README](../README.md)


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

Every project-scope and local install is gone afterwards, whichever project you ran it from; the installer does the same on a replace and prints a restore command for each (see [Restoring a project or local install](updating.md#restoring-a-project-or-local-install)). Run it from outside any project (`cd ~` first): then it leaves every project's `.claude/settings.json` alone. Run inside a project that declares codeo, it also removes `codeo@codeo` from that project's `enabledPlugins` and the `codeo` entry from its `extraKnownMarketplaces`, and the file shows as modified in `git status`.

superpowers is separate: `claude plugin uninstall superpowers@superpowers-marketplace` (add `--scope project` for a project-scope install).

Under `agy`, uninstall the two plugins:

```bash
agy plugin uninstall codeo
agy plugin uninstall superpowers
```

Then delete the engine that `codeo engine` saves, the file `engine` in `$CODEO_HOME`. With `CODEO_HOME` unset it is `~/codeo/engine` where `~/codeo` exists and is not a git checkout, else `${XDG_DATA_HOME:-~/.local/share}/codeo/engine`.

The containers that `codeo` creates for one GitHub owner share one `~/.gemini` volume, which holds the `agy` plugin folder, so uninstalling a plugin in one of them removes it from all of them.

What stays in each project that used codeo, unless you ran one of the commands above inside it:

- `.codeo/`, with the config and every dossier, committed to the project's repository
- `docs/plans/`, the plans
- `.claude/settings.json`, which still declares both marketplaces and plugins

What stays on the host, when `install.sh` (without `--plugin-only`) or the `codeo` command put it there. `claude plugin uninstall` does not remove any of these files, and `install.sh --cli-only` installs only them:

- `~/.local/bin/codeo`, the command; the command's directory holds the six scripts and the command's sandbox clones: it is `$CODEO_HOME`, or with that unset `~/codeo` where it exists and is not a git checkout (`install.sh` writes the scripts there), else `${XDG_DATA_HOME:-~/.local/share}/codeo` (a project's own command has its codename in place of `codeo`); the man page `~/.local/share/man/man1/codeo.1`; and the two completion files, `~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo`. Delete them when you no longer want the command, after the two steps below, which need that directory and the `codeo` command. That directory can also hold `codeo-worktree.sh` and, under `worktrees/` (or `CODEO_WORKTREE_ROOT`), the bare mirrors and worktree issue workspaces: push or remove any work in a worktree before you delete it.
- Each pool host, when you enrolled one. Run `codeo serve remove <name>` for each before you uninstall the host service: it reads the service's key from the `<codename>-serve-<owner>` volume (`codeo-serve-<owner>` for codeo itself; `-<8 hex>` follows when the serve home is not `~/<codename>` (`~/codeo` for codeo itself), see [Updating the codeo host command](updating.md#updating-the-codeo-host-command)) to take that key off the host, and stops with `cannot read the key on the volume` once the volume is gone, and needs the home image (`codeo home --rebuild` builds it). `pool.conf` in that directory stays, without the hosts you removed. A host that ran `codeo serve install` is a controller, not a worker: `serve remove` cannot take a key off it, and its own `authorized_keys` line, `serve.conf` and volume stay until `codeo serve uninstall` runs there. A worker whose controller cannot be reached is cleaned with `codeo serve uninstall` on the worker: it needs neither `gh` nor Docker for a worker with a name (an unnamed worker's uninstall also clears the volume when `gh` and Docker answer), removes the `authorized_keys` line, `serve.conf` and `docker-config`, returns the host to unconfigured and, for a worker with a name, prints the `codeo serve remove <name>` to run on the controller when it is reachable (an unnamed worker prints only `serve: uninstalled`).
- The host service, when you set it up. Run `codeo serve uninstall` after the pool hosts are removed: it removes the `authorized_keys` line, `serve.conf` and the `<codename>-serve-<owner>` volume (or, while a container still uses the volume, empties it; remove it with `docker volume rm` after removing the home container). Without it, a forced-command key stays authorized in `~/.ssh/authorized_keys`.

To take codeo out of a project, delete `.codeo/` and `docs/plans/` (or keep the plans), and remove the `codeo` entries from `extraKnownMarketplaces` and `enabledPlugins` in `.claude/settings.json`, then commit.
