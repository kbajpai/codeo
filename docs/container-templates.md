# The container templates

This page is the reference for the dev container and sbx sandbox files codeo writes into a project: what is codeo's and what is yours, which files are managed and which are seeds, where each name comes from, and where your own toolchain goes. The command that uses them is described in [Setting a project up](setting-up.md), and the container's own behaviour in the [dev container README](../.devcontainer/README.md).

## Contents

- [What is codeo's and what is yours](#what-is-codeos-and-what-is-yours)
- [Managed and seed files](#managed-and-seed-files)
- [How a managed file is classified](#how-a-managed-file-is-classified)
- [Where each name comes from](#where-each-name-comes-from)
- [Adding your toolchain](#adding-your-toolchain)
- [The C# + Angular example](#the-c--angular-example)
- [Adopting the templates](#adopting-the-templates)

## What is codeo's and what is yours

`scripts/containers.sh` renders the templates under `templates/containers/`, and the generic scripts under `.devcontainer/scripts/`, into the project from its `.codeo/config.json`. The table lists every place where a shipped file names a project, a branch or codeo itself (found by searching the templates, the scripts and the libraries for `kbajpai`, `codeo-`, `main` and `master`), and says what it is:

- **Placeholder**: the file names the project or its base branch, so it carries a placeholder (`@CODENAME@`, `@REPO_SLUG@` or `@BASE_BRANCH@`) that the render fills in.
- **Intentionally codeo's**: the name is the plugin's own (a product name, a marker, an environment variable), and every project keeps it.

| File or setting | What it held | What it is |
|---|---|---|
| `.devcontainer/codeo`, the raw download URL of the `codeo` command (its install line, and `codeo update` in any project but codeo's own) | the branch `main` | Placeholder: `@BASE_BRANCH@` |
| `.devcontainer/codeo-container.sh`, the base ref of a new issue's checkout | the branch `main` | Placeholder: `@BASE_BRANCH@` |
| `.codeo/overlays/init.md`, the branch the home checkout is on | the branch `main` | Placeholder: `@BASE_BRANCH@` |
| `.devcontainer/codeo`, the repository in the raw download URL | the repository's slug | Placeholder: `@REPO_SLUG@` |
| `.devcontainer/codeo-container.sh` and `.sbx/codeo-sandbox.sh`, the repository they clone; `.devcontainer/codeo-serve.sh`, the default `CODEO_REPO_URL` it writes to `serve.conf` (the repository the containers it starts clone); `.devcontainer/codeo-pool.sh`, the default `CODEO_REPO_URL` its holder lookup reads issue comments from; `.devcontainer/codeo-track.sh`, the slug it derives for its `gh` comment calls | the repository's slug | Placeholder: `@REPO_SLUG@` |
| `.sbx/codeo-sandbox.sh`, the name of a sandbox for issue N | `<codename>-N` | Placeholder: `@CODENAME@` |
| `.devcontainer/devcontainer.json`, the container name and the three volume names | `<codename>`, `<codename>-gh`, `<codename>-git`, `<codename>-gemini` | Placeholder: `@CODENAME@` |
| `.devcontainer/codeo` (the `~/<codename>` home directory), `.devcontainer/codeo-serve.sh` and `.devcontainer/codeo-pool.sh` (`~/<codename>`; the `<codename>-serve-<owner>` volume (`-<8 hex>` follows when the serve home is not `~/<codename>` (`~/codeo` for codeo itself), see [Updating the codeo host command](updating.md#updating-the-codeo-host-command)); the `<codename>-<owner>-N` containers and the legacy `<codename>-N` container; the `/workspaces/<codename>-N` clone path in a container; the `<codename>-dev:<codename>-<owner>-home` image and the legacy `<codename>-dev:<codename>-home` image; the legacy `<codename>-home` container, which `codeo-serve.sh` looks for beside `<codename>-<owner>-home`; and the `<codename> home --rebuild` hint `codeo-serve.sh` prints), `.devcontainer/codeo-container.sh` (the `<codename>-<owner>-home` and `<codename>-<owner>-N` containers, the `<codename>-dev` images, the `<codename>-gh-<owner>`, `<codename>-git-<owner>` and `<codename>-gemini-<owner>` volumes) and the `.codeo/overlays/` seeds (the `<codename>-N` container pattern) | the project name | Placeholder: `@CODENAME@` |
| The file names `codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo-serve.sh`, `codeo-pool.sh` and the `codeo-<kind>.sh` forms the `codeo` command builds from them | the plugin's own scripts | Intentionally codeo's |
| The `codeo-sandbox:`, `codeo-container:` and `codeo-root:` prefixes of the scripts' messages | the plugin's own scripts | Intentionally codeo's |
| `~/.codeo-sandbox` and the `CODEO_SANDBOX_MARK` variable (`.devcontainer/scripts/session-title.sh`, `.sbx/codeo-sandbox.sh`) | the marker that says a shell is inside a sandbox | Intentionally codeo's |
| `.devcontainer/scripts/codeo-root.sh` | the lookup of the installed plugin | Intentionally codeo's |
| The `CODEO_*` environment variables and the `.codeo/` directory | the plugin's settings and state | Intentionally codeo's |
| The home clone's folder name, which `.devcontainer/scripts/role.sh` reads | `<codename>-home` | Placeholder: `@CODENAME@`; the clone `setup --containers` ran in is a home checkout only when its folder has this name |
| The command name `codeo` and its install path `~/.local/bin/codeo` (the install line in `.devcontainer/README.md`) | the host command: a single `~/.local/bin/codeo` installation manages multiple projects through its per-user project registry (`codeo project add`), auto-detecting the project from `.codeo/config.json` inside a registered checkout and accepting `--project <codename>` anywhere else (keeping each project's helpers, lookup clone and state under its own `${XDG_DATA_HOME:-~/.local/share}/<codename>` or legacy `~/<codename>` directory, and refreshing only an adopted project's helper scripts during `codeo update` so `~/.local/bin/codeo`, `codeo.1` and shell completions stay intact). Installing a project's rendered command at `~/.local/bin/codeo` still replaces whatever was there, or installing it under `~/.local/bin/<codename>` keeps a standalone per-project binary | Intentionally codeo's |
| The man page name `codeo(1)` and its install path `~/.local/share/man/man1/codeo.1` (the install line in `.devcontainer/README.md`, which `codeo update` refreshes); and the completion paths `~/.local/share/bash-completion/completions/codeo` and `~/.local/share/zsh/site-functions/_codeo` (the same install line, which `codeo update` also refreshes) | the manual of the host command and its shell completions (the same name and paths for every adopted project): the command name `codeo(1)`, the install path and the `.TH` line stay codeo's, as the command has that name and shares its one-per-machine condition; the codename-dependent names in the page (`~/<codename>`, `<codename>-home`, `<codename>-<N>`) are placeholders, filled like the command's own help | Intentionally codeo's: the name, the paths and the `.TH`; the codename is a placeholder |
| `kbajpai/codeo` in `scripts/codeo-init.sh`, `scripts/setup.sh` and `lib/codename.sh` (`CODEO_PLUGIN_REPO`, default `kbajpai/codeo`) and the `codeo-init.sh` usage text | the plugin's own source repository | Intentionally codeo's |

A project that is not codeo therefore carries its own name, its repository and its base branch in every shipped file, and codeo's own name only where the plugin's own scripts and settings are meant.

## Managed and seed files

`scripts/containers.sh` writes two kinds of file.

**Managed** files are rewritten from the template by `--force` and classified against it by `--check`; `/codeo:doctor` runs the same check as its `containers` check ([how doctor reports each class](#how-a-managed-file-is-classified)):

- `.devcontainer/codeo`
- `.devcontainer/codeo-container.sh`
- `.devcontainer/codeo-host.sh`
- `.devcontainer/codeo-serve.sh`
- `.devcontainer/codeo-pool.sh`
- `.devcontainer/codeo-worktree.sh`
- `.devcontainer/codeo-track.sh`
- `.sbx/codeo-sandbox.sh`
- `.devcontainer/codeo.1`
- every file under `.devcontainer/scripts/` (`codeo-root.sh`, `container-name.sh`, `devcontainer-start.sh`, `folder-check.sh`, `gcp-guard.sh`, `home-launch.sh`, `home-sync.sh`, `host-mode.sh`, `image-check.sh`, `plugins.sh`, `role.sh`, `session-title.sh`, `window-title.sh`), copied as they are, with no placeholder filled

`.devcontainer/codeo.1` is the manual page `codeo update` downloads beside the command, into `~/.local/share/man/man1/codeo.1`; its `.TH` line carries the codeo version, and `codeo` and the install path stay codeo's own, like the command name. A project that has not re-rendered its files has no `.devcontainer/codeo.1` on its base branch: `codeo update` then prints a note, `codeo: note: ...; the man page was not updated`, on stderr, updates the command and its six scripts, and does not fail.

**Seed** files are the ones a project edits. They are written only when absent, never overwritten, even by `--force`, and never checked:

- `.devcontainer/Dockerfile`
- `.devcontainer/devcontainer.json`
- `.sbx/claude-image`
- `.codeo/overlays/issue.md`, `init.md`, `triage.md`, `cleanup.md`, `plan.md`, `implement.md`, `qc.md`, `close.md` and `release.md`

The Dockerfile's pins (the `ARG` lines named in [Installing](installing.md#what-is-downloaded-and-not-verified)) are refreshed in the template at each release by `tools/pins.sh`. As the Dockerfile is a seed file, a project that wants newer pins copies those lines from the template.

The seeds cover every guarded skill but `docs`: `role.sh` guards `docs` as home-only, a `--containers` project has no overlay that calls it, and `/codeo:docs` runs wherever it is invoked. To guard it, add a `## role-guard` section to `.codeo/overlays/docs.md` that runs `bash .devcontainer/scripts/role.sh --check docs`, as the other overlays do.

The seeds `.devcontainer/devcontainer.json` and the overlays `init.md`, `cleanup.md` and `close.md` carry the codename. After a change of codename, `--force` rewrites the managed files only: delete those seeds, then run `--force` again to write them with the new name (or edit the old name in them by hand). `/codeo:doctor` cannot tell an old name in a seed from a deliberate one, so it does not check them. Rename the home clone's folder to `<newname>-home` too: under the old folder name the role check reads a host clone with no lock as `stray` and refuses the home skills there. Existing `<old>-N` containers and volumes keep the old name.

The overlay `.codeo/overlays/init.md` holds the "Try the host service first" paragraph, which makes `/codeo:init` in the home container call `home-launch.sh`. Because it is a seed, a project that already has the file keeps its old text and `/codeo:init` prints the manual commands as before. To bring it up to date, delete `.codeo/overlays/init.md` and run `bash <plugin>/scripts/containers.sh`, which writes the absent file from the template (an edit of your own in it is then lost, so keep a copy), or copy the paragraph from `templates/containers/.codeo/overlays/init.md` by hand.

The Dockerfile is the project's own, so `image-check.sh` is how a project learns that its image is behind it. The launcher records the SHA-256 of the Dockerfile an image was built from, and the check compares it with the Dockerfile in the clone: `match` and `other-route` (an image VS Code built) and `no-dockerfile` report nothing wrong, `unverifiable` (an image with no record) asks for a rebuild, and `mismatch` fails `/codeo:doctor` and names the rebuild command. The [dev container README](../.devcontainer/README.md#what-the-image-records) has the labels, the variables and the full verdict table.

Run it from inside the project, where `<plugin>` is the installed plugin's directory (the script is in the plugin, not in the project). `bash .devcontainer/scripts/codeo-root.sh` run inside a project that has the container scripts prints it and exits 0, or exits 1 with one `codeo-root:` line when it finds no installed codeo (`CODEO_ROOT` overrides the lookup; one set to a directory without `scripts/lock.sh` fails). Otherwise it is the `installPath` recorded for `codeo@codeo` in the plugin registry, `~/.claude/plugins/installed_plugins.json` (an entry for another project is skipped; `CLAUDE_CONFIG_DIR` replaces `~/.claude`), a directory under `~/.claude/plugins/cache/` in a default install, and the command fails when that directory has no `scripts/lock.sh`. The command:

```bash
bash <plugin>/scripts/containers.sh [--check] [--force [--allow-downgrade]]
```

- Without a flag, a file that is absent is written and a file that exists is left alone.
- `--force` rewrites the managed files; the seed files still stay. It refuses the whole run when any managed file is `newer` than its template: it prints `containers: newer <path>` for each such file, writes nothing and exits 1, so a project is never left with half its scripts downgraded. `--allow-downgrade` (valid only with `--force`) overrides the refusal and rewrites every managed file from the template; the better fix is a newer plugin, set through `plugin.ref`.
- `--check` writes nothing and classifies each managed file (see [How a managed file is classified](#how-a-managed-file-is-classified)). It skips the seed files. `--check` and `--force` do not go together.
- `--stamp` numbers codeo's own templates (see the same section); it is for editing the plugin, not a project, and goes with no other flag.

Each file gets one output line: `containers: wrote <path>` or `containers: skip <path>` (it exists and was left alone) without `--check`, and `containers: ok|older|newer|edited|missing <path>` with it. The exit status is 0 on success, 1 when `--check` finds an `older`, `edited` or `missing` file, when `--force` refuses a `newer` one, or when the config is unusable (a missing key or a name that fails the rules below), and 2 on a usage error. A `--check` whose only non-`ok` files are `newer` exits 0, except in codeo's own checkout, where the templates are the source: there a `newer` file is drift and `--check` exits 1 too, with one line on stderr, `containers: a newer copy here is drift: the templates in this checkout are the source; run containers.sh --stamp if you changed a template, or containers.sh --force --allow-downgrade to restore the copy`.

Running it twice writes nothing the second time, and a seed you edited stays as you left it.

**What a seed must keep.** The managed scripts rely on parts of the seeds, and a seed that is kept is not checked against the templates, so `--check` and `/codeo:doctor` do not notice when a part is gone (setup and the wizard print one note saying so). Keep:

- In `.devcontainer/Dockerfile`: the `dev` user with UID 1000 (`codeo-container.sh` runs `docker exec -u root` to `chown dev:dev /workspaces` and mounts the volumes at `/home/dev/.config/gh`, `/home/dev/.config/git` and `/home/dev/.gemini`), `gh`, Claude Code (`claude`), and agy, the optional second reviewer. The image installs it and fails the build when `agy --version` fails, so the build needs the installer reachable, and an unsupported architecture or an unreachable installer fails the build; `devcontainer-start.sh` lists a sign-in to-do while it is installed and not signed in (or not verified as signed in), and signing in later is running `agy` once in a terminal ([details](review-engine.md#limits)).
- In `.devcontainer/devcontainer.json`: `"runArgs": ["--name=${containerWorkspaceFolderBasename}", ...]`, which names the container after its folder (`<codename>-home`, `<codename>-<N>`), and the three `mounts` volumes `<codename>-gh`, `<codename>-git` and `<codename>-gemini` at `/home/dev/.config/gh`, `/home/dev/.config/git` and `/home/dev/.gemini`.
- In each `.codeo/overlays/*.md`: the `## role-guard` section, which the skills fetch by name to run the role check (without it the guard does not run), and, in `init.md` and `close.md`, the `## host-workflow` section; `cleanup.md` also keeps its `## removal-command` section.

## How a managed file is classified

Each managed file carries a revision stamp, `# codeo-template: N`, on its second line (the first stays the shebang); `.devcontainer/codeo.1` carries `.\" codeo-template: N` on its first line. `N` is the revision of that file's template: it rises whenever the template's content changes, one number per file, and rendering never touches the line. A project file with no stamp is one written before stamps existed, and counts as older. The seed files are not stamped and not classified.

`templates/containers.manifest` lists every managed template with its revision and the SHA-256 of its content, one line per file. The suite compares it with the templates, so a template edited without a new revision fails the test. `bash scripts/containers.sh --stamp` is for editing codeo's own templates: it gives each changed template the next revision and rewrites the manifest. It takes no other flag and needs no project config.

`--check` compares each managed file in the project with the rendered template and puts it in one class:

```mermaid
flowchart TD
    F[managed file in the project] --> E{exists?}
    E -- no --> M[missing]
    E -- yes --> B{bytes equal to the rendered template?}
    B -- yes --> OK[ok]
    B -- no --> S{stamp in the file vs stamp in the template}
    S -- file has no stamp, or lower --> O[older]
    S -- file higher --> N[newer]
    S -- equal --> ED[edited]
    O --> A1["doctor: fail, prints the --force refresh command"]
    M --> A1
    ED --> A2["doctor: fail, locally edited, review the diff first"]
    N --> A3["doctor: ok with a note naming plugin.ref, no --force command"]
    N --> A4["--force: refuses all, writes nothing, exit 1; --allow-downgrade overrides"]
    N --> A5{"--check: the project is codeo's own checkout?"}
    A5 -- no --> A6["exit 0 when nothing else differs"]
    A5 -- yes --> A7["exit 1, drift: the templates here are the source"]
```

- `ok`: the file equals the template.
- `older`: the file's stamp is lower than the template's, or it has none; the plugin has moved on and `--force` brings the file up to date.
- `edited`: the same stamp but other content; someone changed the file in the project.
- `newer`: the file's stamp is higher than the template's; the project holds a later revision than the plugin's templates, which means the plugin in use is behind the project.
- `missing`: the file does not exist.

A file that is both newer-stamped and hand-edited is reported only as `newer`: the plugin does not have the later template, so it cannot tell an edit from that template's own content, and reporting `edited` would send you to `--force`, which would downgrade the file.

A stamp of ten or more digits, or any other malformed stamp, counts as no stamp: such a file is `older`, and `--force` overwrites it.

`/codeo:doctor` reports each class in its `containers` check:

- `older` and `missing` files fail the check, listed under `older than the plugin's templates or missing:`, with the refresh command `bash <plugin>/scripts/containers.sh --force`.
- `edited` files fail the check, listed under `locally edited:`; the refresh command carries a reminder that it overwrites them, so review the diff first.
- `newer` files do not fail the check. The check stays `ok` and its message carries a note, `newer than this plugin's templates: <files>; the plugin is behind the project, so set plugin.ref in .codeo/config.json to a release that carries them and update the plugin`. When a newer file is present the message names no `--force` command, because `--force` would refuse it. When another file is also `missing`, the message adds `to restore the missing files without touching the newer ones, run: bash <plugin>/scripts/containers.sh (it writes only absent files)`: the plain run, with no flag, writes only the absent files and leaves the newer one alone.

## Where each name comes from

| Placeholder | Config key | Default | Example |
|---|---|---|---|
| `@CODENAME@` | `codename` | none: it is required, and the script stops saying how to set it (`/codeo:setup --containers` writes it from the repository name) | `shop` gives the containers `shop-<owner>-home` and `shop-<owner>-<N>` (`<owner>` is the lowercase slug of your GitHub login) and the credential volumes `shop-gh-<owner>`, `shop-git-<owner>` and `shop-gemini-<owner>`; the `devcontainer.json` route for VS Code keeps the bare names and the shared `shop-gh`, `shop-git` and `shop-gemini` volumes; changing it later means `--force` and re-seeding the seeds that carry it (Managed and seed files) |
| `@REPO_SLUG@` | `repo.owner` and `repo.name`, joined with a slash | none: both are required, and the script stops naming the missing key | `acme-co/shop` |
| `@BASE_BRANCH@` | `baseBranch` | `main` | `develop` makes the `codeo` command download from, and the checkouts start from, `develop` |

The script checks each value before it writes anything, and stops with exit status 1 and one message when a value fails:

- `codename`: lower-case letters, digits and single hyphens, starting with a letter (`^[a-z][a-z0-9]*(-[a-z0-9]+)*$`).
- `repo.owner` and `repo.name`: a GitHub owner and repository name. The owner starts with a letter or digit and holds letters, digits, dots, underscores and hyphens; the name holds the same characters and may start with any of them. A dot or underscore comes through unchanged.
- `baseBranch`: starts with a letter or digit and holds letters, digits, dots, underscores, slashes and hyphens.
- `baseBranch`, `repo.owner` and `repo.name` may not be `TODO-set-me`, the marker `/codeo:setup` writes for a value it could not read.

The container also needs `plugin.repo`, `plugin.ref`, and `plugin.sha` in the default branch's `.codeo/config.json` to install codeo; `/codeo:setup --containers` writes them from the newest release, and `/codeo:doctor` fails the `containers` check while `plugin.repo` or `plugin.ref` is absent (and fails `plugin-allow` if `plugin.sha` is absent or mismatched). The container reads the pin strictly from `origin/<base>:.codeo/config.json` (never from the untrusted working tree) and installs codeo only from a repository named in the default branch's `plugin.allow` (by default its own `plugin.repo`), at a `vN.N.N` tag matching `plugin.sha` both remotely and on the installed marketplace/clone `HEAD`; otherwise it prints `plugins: refusing <repo>@<ref>: <reason>` and installs nothing (see [Troubleshooting](troubleshooting.md#checks-from-codeodoctor)). A fresh repository's `/codeo:doctor` shows the `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass` and `ruleset-branches` rows as ❌ until its rulesets exist, and `plugin-allow` as ❌ until the config that pins the plugin is on the default branch.

A codename that is a prefix of another name, for example `shop` beside the repository `shop-api`, does not change the longer name: only the placeholder is replaced.

Nothing defaults to codeo's own values. The settings themselves are described in [Configuration](configuration.md).

## Adding your toolchain

The Dockerfile is stack-neutral: Ubuntu with `git`, `jq`, `gh`, Claude Code and agy (the optional second reviewer, see [the second reviewer](review-engine.md)), running as the non-root user `dev`, with no language runtime. Your build tools go in one place, the section between the two marker comments:

```dockerfile
# ---- Project toolchain (yours) -----
# ... your RUN lines, as root ...
# ---- End project toolchain -----
```

Put every `RUN` for your compilers, SDKs and CLIs inside it and nowhere else, so that comparing the file with a newer template stays a small diff. The section runs as root, before the `dev` user takes over. The Dockerfile is a seed, so the script never rewrites what you put there.

A tool the project needs is installed in the Dockerfile's toolchain section and named in `tools` in `.codeo/config.json`, so adding a package means updating two places. `tools` holds command names (`shellcheck`, not the package that provides it), and no versions. Only a name listed in `tools` that the container lacks is reported: container start prints a TODO naming the command and `/codeo:doctor` fails its `tools` check. A package in the Dockerfile that `tools` does not list triggers nothing.

A runtime you want only as a tool in the container, such as `python3` for bulk edits and JSON transforms in a session, belongs in the same section, as `RUN apt-get update && apt-get install -y --no-install-recommends python3 && rm -rf /var/lib/apt/lists/*`. codeo's own container installs `python3` in its toolchain section and still commits only plain bash.

Then tell codeo how to build and test, in `suites` in `.codeo/config.json`: each suite has a `name`, the `paths` that make it run, a `build` command and a `test` command, and optionally `filter` and `parallel`. The fields are in [Configuration](configuration.md), and `/codeo:doctor` checks that each suite's commands are found.

The toolchain section configures the dev container image only. The sandbox runs Docker's pinned image and does not get it; [the sandbox's README](../.sbx/README.md#what-the-sandbox-contains) says what that means for a build. The example's suites were run in the dev container.

If a build needs more than the image holds, such as a different pinned sandbox image, edit the seeds `.sbx/claude-image` and `.devcontainer/devcontainer.json` the same way.

## The C# + Angular example

`examples/csharp-angular/` is a worked adoption for a C# API, an Angular web app and Kubernetes manifests. It holds:

- `examples/csharp-angular/.devcontainer/Dockerfile`, whose toolchain section installs the .NET SDK, Node, a headless Chromium for the Angular tests, the Docker CLI and `kubectl`; its downloads are pinned and checked (the Chromium archive and the packages `npx` fetches are the exceptions, listed in [Installing](installing.md#what-is-downloaded-and-not-verified); apt packages are signature-checked, not version-pinned), and `bash tools/pins.sh check` judges them like the core Dockerfile's
- `codeo-suites.json`, the three suites (`api`, `web`, `k8s`) as they would sit in `suites`
- `api/`, a small .NET API with a test project
- `k8s/`, the Kubernetes manifests for the API and the web app
- `web/`, the Angular app, generated and shipped as is (its `package.json`, `angular.json`, `src/` and the rest; no `node_modules`)
- `examples/csharp-angular/scripts/generate-web.sh`, which regenerates that app into `web/` (it refuses when `web/angular.json` exists: delete `web/` first), and `examples/csharp-angular/scripts/run-suites.sh`, which runs every suite in `.codeo/config.json`, build then test

The example has not been built by this repository's tests: its suite never runs .NET, Node or Docker, and it uses stub commands in their place. To use it in a project that adopted the templates:

1. Copy the toolchain section of `examples/csharp-angular/.devcontainer/Dockerfile` into the section between the markers of your `.devcontainer/Dockerfile`.
2. Merge the suites in `examples/csharp-angular/codeo-suites.json` into the `suites` array of your `.codeo/config.json`.
3. Copy `api/`, `web/` and `k8s/` from `examples/csharp-angular/` (in a checkout of codeo or the installed plugin's directory) into your project's root, put `examples/csharp-angular/scripts/run-suites.sh` in a folder named `scripts` there, and commit them. The suites use project-root paths (`api`, `web`, `k8s`), and `run-suites.sh` takes the folder above its own folder as the project root. To regenerate `web/` first, on a host with Node, delete `examples/csharp-angular/web` and run `bash examples/csharp-angular/scripts/generate-web.sh`.
4. In the issue's container, run `bash ./scripts/run-suites.sh` from the project root to run every suite's build and test.

To check the whole example in one command, run `bash examples/csharp-angular/scripts/host-run.sh <owner>/<repo>` from a checkout of codeo. It needs Docker running, `git`, `gh` logged in, `jq`, an existing public, otherwise empty throwaway GitHub repository, `web/` as the example ships it, and, for doctor's `deps` check to pass, bash 4.3 or newer on the host (the script itself runs under bash 3.2, so an older host sees `fail deps`, which it accepts and prints). It builds the neutral template image, copies the example into a clone of that repository, runs the wizard, pushes, starts the issue container `shopdemo-1` and runs the three suites in it, then prints doctor's output. On a host that has the project's toolchain and the plugins installed, `fail ruleset` (a fresh repository has no branch ruleset) is the one failure a fresh adoption is expected to show; a host without them also shows the `deps`, `superpowers` or `suites` check. Those, the other `ruleset-*` rows and a `plugin-allow` that says only that the base branch's config cannot be read are the only doctor failures it accepts; any other failure stops the run. It ignores the `CODEO_CONTEXT`, `CODEO_REPO_URL`, `CODEO_RAW_URL`, `CODEO_TRACK` and `CODEO_HOME` overrides (it unsets them and prints which were set), because they would redirect the throwaway run to another repository or directory, and it checks the toolchain in the issue container before running the suites. It removes nothing: it prints the commands that remove what it created, and the work clone's path to `cd` to first, and you run them.

## Adopting the templates

One command adopts the whole setup in a project that has a GitHub repository and a clone with an `origin`: `scripts/codeo-init.sh --env containers`, or `/codeo:setup --containers` where codeo is already installed. Either writes `.codeo/config.json` and then runs `scripts/containers.sh`. Once the files are on the base branch, the project's `codeo` command is installed with the line in [.devcontainer/README.md](../.devcontainer/README.md#using-this-in-another-project). [Setting a project up](setting-up.md) describes these two ways to adopt.

```mermaid
flowchart TD
    A[GitHub repo + clone with origin] --> B{adopt how?}
    B -- one command --> C["curl codeo-init.sh | bash -s -- --env containers"]
    B -- already installed --> D["/codeo:setup --containers"]
    C --> E[fetch release, install plugins]
    E --> F[write .codeo/config.json]
    D --> F
    F --> G[containers.sh renders templates/containers with config names]
    G --> H[".devcontainer/ .sbx/ .codeo/overlays/"]
    H --> I[doctor: containers check]
    I --> J[commit and push to base branch]
    J --> K["codeo issue N -> container or sandbox"]
```

Commit the files it wrote and push them to the base branch; after that, `codeo issue <N>` opens an issue in a container or a sandbox. Four conditions decide whether it works:

- **Private repositories work when you are signed in.** The image is built from the clone's own `.devcontainer` or from the Git URL: `codeo home` builds from a clone with a Dockerfile that the script runs from or `codeo` is started in only when it is on the base branch (`codeo` also passes a clone on only when its `origin` is this repository), `codeo issue` uses that clone only when it is on the issue's branch and otherwise builds that branch from the remote and says why, `CODEO_REPO_URL` set means no clone is used, and `CODEO_CONTEXT` overrides all of it (see [which Dockerfile a build uses](../.devcontainer/README.md#which-dockerfile-a-build-uses)). With a token (`GH_TOKEN`, then `GITHUB_TOKEN`, then `gh auth token --hostname github.com`) the `codeo` command's downloads, `codeo update` and the git operations authenticate, the container's clone is made with the container's own git credentials first and gets the token for that one command only when that fails, and the image is built from a host clone of `.devcontainer` when Docker cannot fetch the Git URL; with none, the public path is unchanged and `CODEO_RAW_URL` never receives a token. See [docs/setting-up.md](setting-up.md) for the details, including the `SHA256SUMS` refusal and the sandbox route's need for the host's own git credentials.
- **The folder you ran it in is named `<codename>-home`.** That clone is a home checkout only under that name. The shipped role guard (`role.sh`) decides it: On the host, a clone is a home checkout when its folder is named `<codename>-home`, it holds no lock and it is on the base branch; a host clone with no lock in a differently named folder reads as `stray`, and the home skills (`/codeo:issue`, `/codeo:init`, `/codeo:triage`, `/codeo:cleanup`, `/codeo:release`, `/codeo:docs` (once the project has added its role-guard overlay for it)) are refused there. `scripts/setup.sh` and the wizard end by printing `the home checkout is a clone whose folder is named <codename>-home` with the current folder's name, and one line more to rename or re-clone it when it differs.
- **The clone is not at `~/<codename>`.** The `codeo` command's home directory (`CODEO_HOME`) defaults to `~/<codename>`, and the codename defaults to the repository's name, so a project cloned to `~/<codename>` (the repository's name made to fit the rule, unless it is set) makes `home`, `issue`, `shell`, `open`, `list`, `default`, `update`, `go` and the sandbox forms of `rm` and `done` stop with "is a git checkout; set CODEO_HOME" (`help`, `--version` and a container's `rm` and `done` do not). Keep the project's clone elsewhere, or set `CODEO_HOME`.
- **One `codeo` command can manage multiple projects.** Install `~/.local/bin/codeo` once (for example with `install.sh --cli-only`), then register each repository with `codeo project add` inside its checkout (or `codeo project add --codename <name> --repo <owner>/<repo> [--base <branch>]`). Inside a registered checkout `codeo` targets that project automatically; outside a checkout pass `--project <codename>`, set a default with `codeo project use <codename>`, or rely on the sole registered project. Each project keeps its own helper scripts and state in its own `CODEO_HOME` directory, `codeo gate --project <codename>` runs the gate in that project's checkout, and `codeo serve sync` shares one controller and worker pool across all registered projects. Installing a standalone copy under `~/.local/bin/<codename>` still works if you prefer separate binaries.
