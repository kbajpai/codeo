# The home checkout, the guard and the tracking comment

## The home checkout

The home role runs `/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`, `/codeo:docs` and `/codeo:release`: the steps that work on the project rather than inside one issue's workflow. It runs on your machine in a clone named `<codename>-home` (for this repository, `codeo-home`) that sits on the base branch, or in your home dev container, `codeo-<owner>-home` ([`.devcontainer/README.md`](../.devcontainer/README.md)). `<codename>` is the optional `codename` in `.codeo/config.json` (this repository sets `codeo`); without one it is the clone's own folder name, so a host clone named `<project>-home` needs `codename` set to `<project>` to be recognised as home.

The home container is the home environment: `codeo go` and `codeo done` run in it, and the host needs no host clone and no host `claude` (the prerequisites are in the [quick start](quickstart.md#1-prerequisites)). A host clone is the fallback. They pick the home in this order:

1. `CODEO_HOME_CLONE`, when it is set: that clone, which must be a home checkout.
2. The home container `codeo-<owner>-home` (or the older `codeo-home`), when there is one; it is started when stopped.
3. The current directory, when it is a home checkout.
4. Otherwise they stop and say to run `codeo home`.

To run the home role in a host clone you need:

- Claude Code, `git`, `jq` and `gh` logged in. `/codeo:doctor` checks the login and, when the project has a board, that the token carries the `project` scope. `jq` is required, not optional. The plugin's scripts read `.codeo/config.json` and the GitHub responses with it and stop without it, except the guard and the hooks described below (a missing `jq` shows as `config.json: invalid JSON`; `install.sh` reports it missing first, and `/codeo:doctor` shows ❌ on the `config` row (`config.json: invalid JSON …`) first and reaches the `deps` row, `deps: missing: jq`, later). The guard does not stop: it reads `baseBranch` and `codename` with `jq` and falls back to `main` and to the clone's folder name, so a clone named `codeo-home` becomes `codeo-home-home` in the guard's eyes and reads as `stray`, and every guarded skill refuses it. `codeo-root.sh` reads the plugin registry with `jq` and finds no installed codeo without it. The hooks read the hook input JSON with `jq` (`hooks/subagent-model.sh` the `cwd` and the subagent's `model`, `subagent_type` and `description`, `hooks/live-signal.sh` the `cwd` and the event name): without `jq`, `subagent-model.sh` exits 0 with a `systemMessage` notice (`codeo: subagent-model: not checking — jq is not installed`), and `live-signal.sh` exits 0 silently, reading the `cwd` as empty and the event name as unset; with no project found it does nothing, and with a lock present it starts `live.sh`, and `live.sh` publishes a signal only when a login is cached in the git directory or `github.sh user login` returns one, and reads the base branch as empty without `jq`: its `github.sh` calls read `.codeo/config.json` with `jq` and stop before they reach `gh`, so without `jq` the lookup yields nothing, and `live.sh` publishes nothing unless a login is already cached (`git config user.name`, the issue's assignee and a placeholder never name a signal).
- The codeo plugin, installed with `install.sh`, the single install command that also installs the `codeo` host command (see [*Installing*](installing.md)); the plugin half needs bash 4.3 or later, `jq`, `git`, `gh` and `claude`.
- A git identity: `git config --global user.name "Your Name"` and `git config --global user.email you@example.com`.
- A clone of the project in a folder named `<codename>-home`, kept on the base branch; codeo fast-forwards it on entry (see *Keeping the home checkout current*), and `git pull` is the way to bring it up to date when it holds no `.devcontainer/scripts/home-sync.sh`.

Keeping it current:

- Claude Code: `claude update`.
- The `gh` login: `gh auth status`; when it fails, `gh auth login`. `/codeo:doctor` checks it too.
- The `codeo` command, its scripts, man page, completions, any installed host `codeo@codeo` plugin, and clean running home checkout: `codeo update` (pass `--cli-only` to skip the host plugin; see [*Updating*](updating.md)). A first install is in the [quick start](quickstart.md).
- The clone: codeo fast-forwards it on entry (and during `codeo update`); on a clone with no `.devcontainer/scripts/home-sync.sh`, run `git pull` on the base branch once, and codeo does it from then on.

It works on Linux, on macOS and on Windows through WSL2. On macOS, `install.sh` and the `codeo` command need bash 4.3 or later (for example from Homebrew), and the `codeo` command also needs `flock` (`brew install flock`); the stock bash 3.2 is too old for them; the role guard and `codeo-container.sh` run on 3.2. Over SSH, `codeo home` can stop at the Docker build with a keychain error until the login keychain is unlocked, and `codeo go` stops on a locked keychain only when a program it runs on this host reads it, and names that program, while `codeo done` does not check it (the headless run behind `go` has the reach described in [Starting and finishing an issue with one command](../.devcontainer/README.md#starting-and-finishing-an-issue-with-one-command)); see [The keychain over SSH on macOS](../.devcontainer/README.md#the-keychain-over-ssh-on-macos). On Windows run everything inside WSL2, `codeo` and `gh` included.

### Keeping the home checkout current

Entering the home checkout fast-forwards its base branch to `origin/<baseBranch>` when that is safe, so the scripts, overlays and plugin pin the home skills run are not weeks old. `codeo home`, `codeo shell home`, `codeo open home` and the `codeo-container.sh sync home` command do it in the home container before they hand over; `codeo go` and `codeo done` do it once, after they have picked the home; and each home skill's overlay runs `.devcontainer/scripts/home-sync.sh` right after the role check. It acts only in the home role: an issue's checkout, a stray clone and a hosted session are never touched.

```mermaid
flowchart TD
    E["codeo home, shell home, open home, go, done<br/>or a home skill"] --> O{"CODEO_HOME_SYNC=off,<br/>or not the home checkout?"}
    O -- yes --> Q1["nothing happens"]
    O -- no --> B{"on the base branch?"}
    B -- no --> N1["home: not synced: not on the base branch"]
    B -- yes --> D{"tracked files changed?"}
    D -- yes --> N2["home: not synced: uncommitted changes"]
    D -- no --> T{"timeout or gtimeout installed?"}
    T -- no --> N3["home: not synced: install coreutils"]
    T -- yes --> F["git fetch origin, bounded by CODEO_HOME_SYNC_TIMEOUT"]
    F -- "no answer or failure" --> N4["home: not synced: origin did not answer / could not fetch"]
    F -- ok --> C{"HEAD against origin/base"}
    C -- same --> Q2["nothing is printed"]
    C -- "ahead" --> N5["home: not synced: ahead of origin"]
    C -- "diverged" --> N6["home: not synced: diverged from origin"]
    C -- "behind" --> M["merge --ff-only, home: fast-forwarded"]
    M --> P{"in the container, and the plugin pin moved?"}
    P -- yes --> R["plugins.sh runs, restart any open session"]
```

It never stashes, resets, rebases, merges a non-fast-forward, checks out or deletes anything. The only writes are `git fetch`, which moves `refs/remotes/origin/<baseBranch>`, and `git merge --ff-only` on a clean checkout that is strictly behind. Untracked files do not count as changes. It always exits 0, so it never stops the command or the skill it runs in. When the checkout is current it prints nothing; otherwise it prints one line starting `home:`:

| Line | What it means and what to do |
|---|---|
| `home: fast-forwarded <base> (<old7> → <new7>)` | The checkout moved to `origin/<base>`. Nothing to do. |
| `home: not synced: uncommitted changes to tracked files` | A tracked file is modified or staged. Commit or discard it, then enter again. |
| `home: not synced: ahead of origin/<base> by <n> commit(s)` | The checkout holds commits `origin` does not. Push them (or move them to a branch) in the home checkout. |
| `home: not synced: diverged from origin/<base>` | Both sides have new commits. Resolve it by hand in the checkout (`git pull --rebase`, or move your commits to a branch first); codeo never merges or discards them for you. |
| `home: not synced: local files would be overwritten by origin/<base>` | The branch can fast-forward, but untracked or local files in the checkout would be overwritten by incoming commits. Move or remove those files, then enter again. |
| `home: not synced: not on <base>` | The checkout is on another branch. Run `git switch <base>`. |
| `home: not synced: origin did not answer within <n>s` | The fetch took longer than the bound. Check the network, or raise `CODEO_HOME_SYNC_TIMEOUT`. |
| `home: not synced: could not fetch origin/<base>` | The fetch failed. Run `git fetch origin <base>` in the checkout to see why. |
| `home: not synced: neither timeout nor gtimeout is installed (brew install coreutils)` | There is no program to bound the fetch, so codeo does not fetch (even if the checkout happens to be current). Install coreutils (macOS), which provides `gtimeout`. |
| `home: plugin pin moved to <ref>; plugins.sh ran, restart any open session` | The fast-forward changed `plugin.ref` or `plugin.sha` in `.codeo/config.json`, and `plugins.sh` refreshed the plugin in the container. A Claude session that was already open still runs the old plugin: restart it. `codeo home` leaves this to the container's own plugin setup, so it prints no such line. |
| `home: plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh` | The refresh failed. Run the command it names inside the container. |
| `home: not synced: this clone has no .devcontainer/scripts/home-sync.sh; run git pull in it once` | The clone is older than the sync. Run `git pull` in it once; after that codeo does it. |

Two variables control it. `CODEO_HOME_SYNC=off` (exactly `off`) skips it silently, and it also silences the launcher's no-script notice (the last row above). `CODEO_HOME_SYNC_TIMEOUT=<seconds>` bounds the fetch, a positive integer, 10 when unset or anything else; it bounds the fetch only, and `plugins.sh` keeps its own limits. Neither is a config key. `codeo-container.sh` forwards each of them, when it is set on the host, into the container commands it runs for `home`, `shell`, `open`, `exec`, `sync` and the start script, so a host override reaches the shell where you then start `claude`.

Each home skill's overlay (`.codeo/overlays/init.md`, `triage.md`, `cleanup.md`, `issue.md`, `release.md`, and `docs.md` when the project has one) carries one sentence after its role check: run `bash .devcontainer/scripts/home-sync.sh` from the project root, relay the one line it prints, never stop the skill on it, and say so in one line when the file is missing. The seeds for these overlays are in `templates/containers/.codeo/overlays/`; `docs` has no seed. A project that already has its overlays adds the sentence by hand, copying it from `templates/containers/.codeo/overlays/<skill>.md`; until it does, entering the home with `codeo` still syncs, and only the skills do not.

## The guard

Each skill asks `.devcontainer/scripts/role.sh --check <skill>` first, and the answer comes from the clone's folder, the workflow lock and the branch. A refusal is one line naming the role, the skill and where the skill does run, and nothing you say lifts it.

| Role | Means | Runs | Refused |
|---|---|---|---|
| `home` | a clone named `<codename>-home`, on the base branch, holding no lock | `/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`, `/codeo:docs`, `/codeo:release` | `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`: they run in an issue's checkout |
| `issue:<N>` | holds the lock for issue `<N>`; in a container also in the folder `<codename>-<N>`, on the host in any folder | `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close` | the home skills: they run in a home checkout |
| `stale:<N>`, `stale:?` | no lock, and not home: `stale:<N>` in a container's folder `<codename>-<N>`, `stale:?` in a `<codename>-home` (container or host clone) off the base branch | nothing | every guarded skill; the line says what became of the workflow, or to switch back to the base branch |
| `mismatch:<N>:<folder>` | a container locked for `<N>` in another folder | nothing | every guarded skill |
| `stray` | a checkout whose `codename` is unset/unreadable, a container whose folder matches neither `<codename>-home` nor `<codename>-<digits>`, or a host checkout that is neither home nor an issue's (no lock, not `<codename>-home`) | nothing | every guarded skill: it is neither the home clone nor an issue's |
| `unguarded` | a hosted web session (`CLAUDE_CODE_REMOTE=true`) | everything | nothing |

`/codeo:doctor`, `/codeo:meta` and `/codeo:setup` are outside the guard. A host or container checkout is never `unguarded`: an unexpected container folder or missing `codename` fails closed to `stray`; only a hosted web session (`CLAUDE_CODE_REMOTE=true`) is `unguarded`. `role.sh` reads `codename` and `baseBranch` from `origin/<defaultBranch>:.codeo/config.json` (falling back to `HEAD:.codeo/config.json`, then the working tree only when neither ref carries it) so working-tree tampering or deletion cannot disarm it.

## Trust boundaries

Three overrides change what the role guard decides. Each is read from the environment of the process that runs the check, and none is authentication: the guard is a convenience that keeps a skill out of the wrong checkout, not a lock against the engineer who runs it.

| Override | Effect | Used by |
|---|---|---|
| `CLAUDE_CODE_REMOTE=true` | every skill runs, whatever the folder or the role | the hosted web session, which has no clone named `<codename>-home` |
| `CODEO_DOCKERENV` | replaces the file the guard looks for to decide it is in a container (default `/.dockerenv`) | the tests |
| `CODEO_CONTAINERENV` | replaces the second such file (default `/run/.containerenv`) | the tests |

A container is claimed when either file exists; a missing path on both claims a host. A refusal the guard gives is lifted by setting one of these, so they belong to the engineer's own environment and to nothing a skill, a hook or a repository sets on the engineer's behalf.

## The edit guard

A plugin hook, `hooks/home-guard.sh` (registered in `hooks/hooks.json` for Claude Code and `hooks.json` for Antigravity / `agy`), enforces two guards:

1. **Checkout edit guard:** refuses a change to the project in a checkout whose role is `home`, `stale:*`, `mismatch:*` or `stray` (from `.devcontainer/scripts/role.sh`, run with `bash`), or on the base branch (`base:<baseBranch>`) of a codeo project without `role.sh` (`--env none`, holding `.codeo/config.json`), so the work goes through an issue: `/codeo:issue`, then `codeo issue <N>`, then the work in that issue's checkout. It judges only the session's project (`$CLAUDE_PROJECT_DIR` / `$ANTIGRAVITY_PROJECT_DIR`, else all directories in `.workspacePaths[]` and `.cwd`) and those projects' worktrees; an edit, a `git -C` target or a `cd` target in any other repository is not judged, and that repository's `role.sh` is never run. A refusal is one line naming the role and the way out.
2. **Agent merge-prevention guard:** blocks `gh pr merge`, `gh pr review --approve` (`-a`), `gh api .../pulls/.../merge`, `codeo gate queue` (`gate.sh queue`), and direct `git push` targeting `<baseBranch>` in any codeo project regardless of role or `CODEO_HOME_EDITS=allow`. Explicit human break-glass is `CODEO_ALLOW_AGENT_MERGE=allow` in the launch environment.

Refused in a guarded checkout:

- `Edit`, `Write` and `NotebookEdit` (Claude Code) and `edit_file`, `write_file`, `replace_file_content`, `multi_replace_file_content`, `write_to_file` and `notebook_edit` (`agy`) of any file in the project, including a new file in a directory that does not exist yet, outside [a docs worktree](#the-docs-worktree).
- These git writes run through `Bash` / `run_command` (respecting `Cwd` / `cwd` / `WorkingDirectory` under `agy`): `commit`, `push`, `merge`, `rebase`, `cherry-pick`, `revert`, `am`, `apply`, `reset`, `stash` and `tag` (even when it only lists tags), `update-index`, `update-ref`, `notes` and `sparse-checkout` (even when they only read), `add` (and its alias `stage`), `rm`, `mv` and `restore`, `checkout -b`, `-B` or `--orphan`, and `switch -c`, `-C`, `--create`, `--force-create` or `--orphan`.

Allowed:

- The file tools in [a docs worktree](#the-docs-worktree).
- Paths strictly under `.codeo/intake/*` and `.codeo/<digits>/*` (never `.codeo/active`, `.codeo/config.json`, `.codeo/overlays/*`, bare `.codeo/`, `..` traversals, or symlink escapes), which is how `/codeo:issue`, `/codeo:init`, `/codeo:triage` and `/codeo:cleanup` keep their notes, drafts and ledgers. `git add` (and `stage`), `rm`, `mv` and `restore` pass only when every pathspec is under `.codeo/intake` or `.codeo/<digits>`, relative or absolute, and a redirection such as `2>&1` or `2>/dev/null` is not a pathspec; `git commit` passes only when everything it would commit (including unstaged tracked changes for `-a`, `--all`, `--al`, and rename sources) is under `.codeo/intake/*` or `.codeo/<digits>/*` and it names no pathspec outside them; `--amend`, `-i`, `--include`, `-o`, `--only`, their abbreviations (`--am`, `--ame`, `--amen`, `--inc`, `--onl`) and a bare `--` are always refused.
- Plain `git checkout` and `git switch`, `worktree`, `fetch`, `pull`, `branch` and every script, so `/codeo:init`'s scratch worktree and the `codeo` command work.
- `issue:<N>` checkouts (for edits and non-base-branch pushes), a repository that is neither a session project nor a worktree of one, a non-codeo project (neither `.devcontainer/scripts/role.sh` nor `.codeo/config.json`), and a path outside any repository.

A Bash command is split at `;`, `&&`, `||`, `|` and `&`, and each `git` segment is judged by the checkout it addresses: `cd`, `git -C`, `git --git-dir`, `git --work-tree`, `git --namespace`, `git --super-prefix`, `git --config-env`, and `git --attr-source` are handled, and an unresolvable `cd` or `-C` target leaves the directory where it was so the command is still judged in the current directory rather than skipped. A command longer than 16 KB (16384 bytes) is not judged. Quoted text is never read as a command. A redirection such as `2>&1` does not split the command. The guard runs on the bash 3.2 and the BSD tools of a stock macOS, as well as on GNU userland; it needs `jq`.

To switch off the edit guard, start Claude Code or `agy` with `CODEO_HOME_EDITS=allow` in the environment, or put it in untracked `.claude/settings.local.json` `env` (never committed settings or container files — `/codeo:doctor` flags committed `CODEO_HOME_EDITS=allow` and `CODEO_ALLOW_AGENT_MERGE=allow`). It lasts for the session started with it, the session cannot set it for itself, only the exact value `allow` counts, and it never lifts the merge-prevention guard (`CODEO_ALLOW_AGENT_MERGE=allow` is separate).

What it does not see:

- A file changed through the shell: `sed -i`, redirection, `rm`, `cp`.
- A nested shell (`bash -c`), a subshell `( … )`, a `$(…)` substitution, and a script's contents.
- Shell control words and prefixes: `if … then git push; fi`, `for … do git push; done`, `{ git push; }`, `! git push`, `time`, `command`, `xargs` and `pushd` before or around a git write.
- `git` writes that stay allowed on purpose (the list is not exhaustive; other working-tree and ref writers such as `read-tree -u`, `checkout-index -f`, `symbolic-ref`, `bisect`, `commit-tree` and `filter-branch` are neither refused nor listed here): `git clean` and `git branch -f` (and `-D`, `-m`), `git checkout -- <path>` and `git checkout .`, `git config`, `git gc` and `git replace`. They change the working tree, a branch or the repository, and the guard does not refuse them.
- `git commit --pathspec-from-file`, which names paths the guard does not read.
- A `cd` target it cannot resolve (`cd -`, a bare `cd`, `cd -- <dir>` or `cd -P <dir>` with an option before the directory, which is read as the target, `cd ~/…`, `cd $VAR/…`, a backtick or $(…) target): the directory stays where it was, so the command after it is judged where it was run, and nothing is refused on account of the target; and a subshell's `cd` carries into the later segments.
- `git` written as a quoted `"git"` or `'push'`, `\git`, a git alias, or a backslash-newline continuation. A git write behind a wrapper such as `sudo`, `env`, `exec` or `nohup`, or after a backtick, is not seen either; and a `>` or `<` glued to the end of a word (`git push>log`) makes the word something other than `push`, so the write is not seen.
- A write into a repository's `.git/` directory.
- A failure of its own: when the hook cannot find out the role, it allows the call and prints a `not checking` notice (see below).

Refuses wrongly (a command that changes nothing in the project, and is still refused):

- A heredoc whose body has a line that starts with a git write (`cat <<EOF` … `git push` … `EOF`): the body is read as commands.
- A quoted `.codeo` pathspec, such as `git add ".codeo/x"`: the quoted word is blanked, so it is not read as a path under `.codeo/` and the add is refused. Write it unquoted.
- `git notes list`, `git sparse-checkout list` and `git tag` with no argument: the refusal is by subcommand.

A guard that fails open says so. When `hooks/home-guard.sh` cannot check, because `jq` is missing, `role.sh` exists but errors, or a command is over 16384 characters, it allows the call and prints `{"systemMessage":"codeo: home-guard: not checking — <reason>"}`; `hooks/subagent-model.sh` does the same, naming `codeo: subagent-model`, when `jq` is missing or an existing `.codeo/config.json` cannot be read and the defaults apply. A refusal wins over a notice. The normal cases print nothing: an empty path or command, a path outside a repository, a project with no `role.sh`, and `CODEO_HOME_EDITS=allow`. The live-signal hook stays silent when it cannot act, by design: a signal is not a guard, so a failure of its own withholds no check.

A clone of a project that has the role check, in a folder not named `<codename>-home`, reads as `stray` and is guarded. The guard comes with the plugin version that carries the hook, so a project has it after it updates and re-pins.

```mermaid
flowchart TD
    A[PreToolUse: Edit, Write, NotebookEdit, Bash] --> B{CODEO_HOME_EDITS=allow?}
    B -- yes --> Z[allow]
    B -- no --> C{file tool or Bash?}
    C -- file tool --> D{path under .codeo/ or outside any repo?}
    D -- yes --> Z
    D -- no --> W{in a marked docs worktree?}
    W -- yes --> Z
    W -- no --> P
    C -- Bash --> E[split into segments, track cd and git -C]
    E --> F{git write that the exemptions do not cover?}
    F -- no --> Z
    F -- yes --> P{checkout is the project or a worktree of it?}
    P -- no --> Z
    P -- yes --> G{role.sh role of that checkout}
    G -- "home, stale:?, stray" --> X[deny with one line]
    G -- "anything else, or no role.sh, or an error" --> Z
```

### The docs worktree

`/codeo:docs` refreshes the docs and man pages from the home checkout without editing it. `scripts/docs-branch.sh open` adds a scratch worktree on a new `docs/refresh-<stamp>` branch from `origin/<base>` and marks it, and the file tools may write there when all three hold:

1. it is a linked worktree of the session's project, not the checkout itself;
2. its git directory holds the `codeo-docs` marker;
3. its branch is `docs/refresh-*`.

Inside it, a path with a `..` segment, anything in or at a `.git`, and a path whose new part goes through a symlink get no exemption. The exemption is for the file tools only: a git write through Bash is judged as anywhere else. Every git write of the refresh, and the pull request, is `docs-branch.sh`'s (a script, which the guard does not judge); it never commits or pushes to the base branch and never force-pushes. The marker only says what the worktree is for. It is not a security boundary: anything that can write the git directory can create it, and the guard fails open.

```mermaid
flowchart LR
    O["open<br/>(docs-branch.sh)"] --> E["edit<br/>(file tools)"]
    E --> D["diff<br/>(docs-branch.sh)"]
    D --> Y{yes?}
    Y -- revise --> E
    Y -- discard --> R["remove the worktree"]
    Y -- yes --> P["push<br/>(docs-branch.sh publish)"]
    P --> PR["pull request"]
    PR --> M["merge<br/>(the engineer)"]
    M -- "wiki waiting" --> W["/codeo:docs wiki"]
```

## Adopting the guard in your project

The guard is the project's to keep. `/codeo:setup --containers` writes `.devcontainer/scripts/role.sh` as a managed script and the nine `## role-guard` overlays as seed files the project may edit; `scripts/codeo-init.sh --env containers` writes the same. Plain `/codeo:setup`, without `--containers`, writes no guard, and a project without one is never refused.

The nine seeds cover the skills but `docs`. `role.sh` guards `docs` as home-only, yet a `--containers` project has no overlay that calls it, so `/codeo:docs` runs wherever it is invoked. To guard it, add a `## role-guard` section to `.codeo/overlays/docs.md` that runs `bash .devcontainer/scripts/role.sh --check docs` and says what each exit means, as the other overlays do.

The ten guarded skills are `issue`, `init`, `triage`, `cleanup`, `docs`, `release`, `plan`, `implement`, `qc` and `close`. Nine of them, all but `docs`, have a seed `## role-guard` section in `.codeo/overlays/<skill>.md` that a `--containers` project gets, and this repository's own overlays carry one for `docs` as well. Each section is plain text that tells the skill to run the project's check first and what each exit means:

- 0: go on.
- 1: print the one line and stop; nothing the engineer says lifts it.
- Anything else: report what was printed and go on.

The check is any script. The one `--containers` writes is `role.sh`; a project may replace it with its own check and point the overlays at that instead. The skill reads the exit and, on exit 1, the one line the check prints; on any exit other than 0 and 1 it reports what the check printed. `/codeo:doctor`'s `overlays` check confirms each section name is a registered point and used once.

codeo's own guard is the worked example: `.codeo/overlays/plan.md` (a one-paragraph section) and `.devcontainer/scripts/role.sh`, whose roles are the table above. The script reads the clone's folder, the lock and the branch, calls `container-name.sh` beside it, and assumes the folder names `<codename>-home` and `<codename>-<N>`, which the rendered containers use. A project whose clones are named otherwise writes its own check for its own layout.

For the point's contract and its generic example, see [`extension-points.md`](extension-points.md#issuerole-guard).

## The tracking comment

An issue's branch, containers, images, volumes, sandboxes and worktrees are recorded in one comment on the issue, found by its hidden marker `<!-- codeo:tracking -->` at the start of a comment body:

```
<!-- codeo:tracking -->
Codeo tracking for #12: branches, containers and their removal.

| Kind | Name | Host | Status | Created (UTC) | Removed (UTC) |
|---|---|---|---|---|---|
| branch | `feat/12-order-export` | | deleted | 2026-11-22T09:00:00Z | 2026-11-23T16:30:00Z |
| container | `codeo-alice-12` | my-laptop | removed | 2026-11-22T09:05:00Z | 2026-11-23T16:20:00Z |
| image | `codeo-dev:codeo-alice-12` | my-laptop | active | 2026-11-22T09:05:00Z | |
| volume | `codeo-alice-12` | my-laptop | removed | 2026-11-22T09:05:00Z | 2026-11-23T16:20:00Z |

Edited by codeo; the table is rewritten, text outside it is kept.
```

Who writes which row, through `.devcontainer/codeo-track.sh`:

- `/codeo:init` adds the `branch` row once the claim is pushed; running it again changes nothing.
- `codeo-container.sh issue` adds the `container`, `image` and `volume` rows, `codeo-sandbox.sh issue` adds the `sandbox` row, and `codeo-worktree.sh` adds the `worktree` row. Host is the host's pool name (the machine's host name for the local machine) when the host service started the container (`CODEO_TRACK_HOST`), else, for any row written on a machine whose `serve.conf` names it with a pool name other than `local`, that pool name, otherwise the machine's host name; `codeo shell`, `rm` and `done` read it to find the host that holds the container.
- `codeo rm <N>` marks the container, its volume and its image `removed`, and `codeo-sandbox.sh end <N>` marks the sandbox `removed`, with the time.
- `codeo-track.sh holder <N>` reads the Host of the issue's container or worktree row that is not removed and writes nothing; `codeo shell`, `rm` and `done` use it.
- `/codeo:close` marks the `branch` `deleted` after it deletes the remote branch. A kept branch stays `active`.
- A row nothing has removed stays `active`; a row on another host is not proof the container still exists.
- A container opened through VS Code's "Clone Repository in Named Container Volume" is recorded as the branch row alone: its container, image and volume are not recorded.

Creating a container or sandbox for an issue that already has an `active` container, sandbox or worktree row lists the rows and asks before it creates another. `codeo issue <N> --yes` answers yes; without a terminal and without `--yes` it stops. The question is asked only when the container or sandbox is missing on this host. A container of that name that already exists on this host, in any state, is refused whatever `--yes` says: `codeo-container.sh` warns and stops, and its message names the ways out (enter it with `shell`, rebuild it with `--rebuild`, or remove it). An existing sandbox is not refused: `codeo-sandbox.sh issue` asks nothing and reuses it. Creating a sandbox while a container `codeo-<owner>-<N>` (or the older `codeo-<N>`) exists on this host is not refused either: `codeo-sandbox.sh` names the container to the tracker, which asks about it even with no active row, and `--yes` answers the question. The tracker is `CODEO_TRACK` when set, else `codeo-track.sh` beside the script; when that file is missing, the scripts print one `note:` line, record nothing, and ask nothing, the question above included.

A record that fails never fails the creation or the removal. When `gh` is missing, not logged in or failing, the tracker prints one `track:` line naming the row to add by hand and goes on. The line ends the failed step with `(gh: <what gh answered>)`, the first line of `gh`'s message with credentials replaced by `<redacted>` (a GitHub token, by its `ghp_`-style or `github_pat_` prefix; the word after `Bearer`; everything after `Authorization:` to the end of the line, with a `Bearer`, `Basic` or `token` scheme word kept, whether the header name is quoted (`"Authorization":`) or has spaces before the colon, except that the value is kept when the name `Authorization` occurs once on the line, unquoted and with at most one space on either side of the colon, and what follows to the end of the line is three or more words of lowercase letters (optionally followed by ` (HTTP nnn)`) whose first word is not `bearer`, `basic` or `token`; a line with the name twice, or a quoted name, is always redacted, so a credential written as three or more such lowercase words is not recognised; 20 or more token characters after `token`, with a quote allowed between them, unless they start like a file path (`/`, `.` or `~`); the rest of a `Cookie` or `Set-Cookie` line; the value after `api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key`, `secret-key`, `secret_access_key` or `secret-access-key`; the value of the `code`, `access_token`, `refresh_token`, `id_token` and `key` parameters of a URL query or fragment; everything from `://` of a URL up to the last `@` before the first `/` or space; when a `:` comes before that `/`, up to the last `@` before the next space, so a password may hold a `/` or an `@`, and a URL with a port and a later `@` also loses its host, port and path (`https://host:443/x?q=a@b.com`); and any run of 40 or more hex digits, so a commit SHA in the message is hidden too) and cut at 200 characters; a refused write (HTTP 403 or 404) adds `; a fine-grained token needs Issues: Read and write` inside the parentheses, and with no `gh` message the line has no parentheses. Edit the comment as you like outside the table: text there is kept. A comment that carries the marker but no recognisable table is reported and left untouched. A comment counts only when the marker is at the start of its body and its author association is OWNER, MEMBER or COLLABORATOR, so a marker quoted or planted by anyone else is ignored; when several comments qualify, the oldest wins. Two first creations at the same moment converge: the one that finds an older comment merges its rows into it and deletes its own. Each edit re-reads the comment just before it writes and, when the comment changed since it was read, merges again; it then writes, reads the comment once more to check that its own row is there, and writes again when another writer erased it. That is at most 5 attempts, and a comment that keeps changing ends in exit 3 with a `kept changing` line and the record left to do by hand. A check that cannot read the comment ends in exit 3 with a `could not verify` line. GitHub's comment API has no compare-and-swap, so the check cannot rule out a row erased by another writer's write that lands after this writer's last check; compare the comment with the issue's containers when in doubt. `confirm` refuses (exit 1) a comment it cannot read, printing `track: could not read the tracking comment for #<n>; not going on`, whatever `--yes` and `--local` say. A failed record is reported by each caller as `note: the tracking comment was not updated (track <subcommand> exited <rc>); see the track: line above`.
