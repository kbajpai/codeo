# Configuration

The settings of a codeo project, kept in `.codeo/config.json`.

[README](../README.md)

The project's settings live in `.codeo/config.json`. It is committed, so everyone on the project shares it. Four keys are required (`schema`, `repo.owner`, `repo.name`, `baseBranch`); every other key is optional and has the default shown. The plugin ignores a key it does not know, so a misspelt key does nothing, but `/codeo:doctor` fails it in its `config-keys` check. A dotted name in the table is a nesting path, written as nested objects (`plugin.ref` is `{"plugin": {"ref": ...}}`); `doctor` fails a flat key that contains a dot. The four required keys fail validation if they are missing or still hold the `TODO-set-me` marker that `/codeo:setup` writes for a value it could not read. `/codeo:doctor` checks that, then `schema`, `plugin-pin`, `plugin-allow` (the pin against the default branch's allow-list), `codename`, `config-keys`, `board` (`board.owner` and `board.projects` are read, and the board counts as set if either is present), `issue.priority`, `ci.requiredChecks` (against the base branch's ruleset, which also reads `repo.*` and `baseBranch`), `labelTypes` (through `ruleset-branches`, which reads each value as a branch prefix), `plugin.repo` (through `ruleset-tags`, which judges the `v*` tag ruleset only when `plugin.repo` names this repository), each suite's `build` and `test`, `container.*` (`container-config`), `cloud.gcp` (`cloud-gcp`), `workspace.runtime` and `workspace.capabilities` (`workspace`), `qc.*` (`qc-config`), plus `tools` (printed only in a dev container, and only when the config lists tools). It does not check `resources`, `environment`, `hooks`, `modules`, `models`, `triage`, `invariants`, `docsDir`, `plansDir`, `skipGlobs` or `stacks`. `plugin-pin` reads `plugin.ref` in every project; that `plugin.repo` and `plugin.ref` are both set is checked only for a project that has container scripts (the `containers` check). `/codeo:setup` writes only the required keys plus an empty `suites` and an empty `resources`; `/codeo:setup --stack <name>` also writes `stacks`.

The table runs in five groups, in this order: required keys, project and suites, board and issues, environment and leases, models and checks. A key written `suites[].name` is a field of each entry in the `suites` list.

<details>
<summary>Required keys</summary>

| Key | Required? | Default | What it does |
|---|---|---|---|
| `schema` | yes | none | The config format version, an integer. It is `1` today; a number higher than the plugin understands is refused. |
| `repo.owner` | yes | none | The GitHub owner of the repository. |
| `repo.name` | yes | none | The GitHub name of the repository. |
| `baseBranch` | yes | none | The branch workflows start from and pull requests target, such as `main`. |

</details>

<details>
<summary>Project and suites</summary>

| Key | Required? | Default | What it does |
|---|---|---|---|
| `codename` | no | none for `scripts/containers.sh`, which refuses a config without one; the dev container's `container-name.sh` and `role.sh` fall back to the clone's folder name. `/codeo:setup --containers` and `scripts/codeo-init.sh` write it (the repository's name made to fit the rule, unless you pass `--codename`) | A short name for the project, used to name its clones and dev containers (`<codename>-home`, `<codename>-<N>`). Lower-case letters, digits and single hyphens, starting with a letter. `/codeo:setup --codename` and `/codeo:doctor` require 2 to 30 characters; `scripts/containers.sh` and `/codeo:setup --containers` require the same, and refuse a config whose codename breaks it before they write anything. After you change the codename, run `bash <plugin>/scripts/containers.sh --force` to rewrite the managed scripts, and delete the seeds that carry the name (`.devcontainer/devcontainer.json` and the overlays `.codeo/overlays/init.md`, `cleanup.md` and `close.md`; the other overlays hold no codename and are left alone) before that run so it writes them again, or edit the old name in them by hand: a seed is never overwritten. Rename the home clone's folder to `<newname>-home` as well: under the old folder name the role check reads a host clone with no lock as `stray` and refuses the home skills there. Existing `<old>-N` containers and volumes keep the old name. |
| `plugin.repo` | no | none | The codeo plugin repository the dev container installs, as `owner/name`. Set it together with `plugin.ref`. |
| `plugin.ref` | no | none | The release tag (`vN.N.N`) of the codeo plugin the dev container installs. Needed together with `plugin.repo`; a branch name or a commit is refused. |
| `plugin.allow` | no | the base config's own `plugin.repo` | The repositories the dev container may install codeo from, as `owner/name`. `plugins.sh` reads it from `origin`'s default branch, never from the checkout, so a branch cannot widen it; `/codeo:doctor`'s `plugin-allow` check applies the same rule. |
| `plugin.sha` | no | none | The 40-character commit the tag in `plugin.ref` must resolve to. `plugins.sh` refuses the install when the tag points elsewhere, and also when the tag cannot be looked up; `doctor` says `ok` (⚠️ in `--markdown`) with `cannot verify plugin.sha` in that case. An empty value is unset. `/codeo:setup --containers` and `codeo-init.sh` write it beside `plugin.ref`. It is not binding on a branch's pin: the allow-list is read from the default branch, so a branch may pin an older tag of an allowed repository. |
| `suites[].name` | yes, per suite | none | The suite's name. |
| `suites[].paths` | no | none (never matches) | Globs of the files that make this suite run; `*` stays within a folder, `**` crosses folders. A suite without `paths` never matches a path itself, but every suite runs when a changed path matches no suite. For a suite whose paths `spec-tests.sh` checks, the match is bash's `[[ == ]]`, where `*` also crosses `/` (see [the tests role](review-engine.md#roles-beyond-review)). |
| `suites[].build` | no, but `/codeo:doctor` fails a suite without one | none | The command `/codeo:implement` and `/codeo:qc` run to build. `/codeo:doctor` fails a suite whose `build` is empty or unset, or whose first word is not found. |
| `suites[].test` | no, but `/codeo:doctor` fails a suite without one | none | The command `/codeo:qc` runs to test. `/codeo:doctor` fails a suite whose `test` is empty or unset, or whose first word is not found. |
| `suites[].filter` | no | none (the whole `test` command is the proof) | A command that runs one test; `{}` stands for the test's name. |
| `suites[].parallel` | no | `false` | `true` lets the suite run at the same time as other parallel suites. |
| `suites[].runner` | no | `"host"` | Execution runner used by `codeo gate` (and filterable in `scripts/run-suites.sh`): `"host"` (runs on the Linux gatekeeper host), `"container"` (builds/reuses `.devcontainer/Dockerfile`, starts optional base-branch `container.composeFile` sidecars, and runs inside Docker), or `"macos"` (streams the trial-merge bundle over SSH to `gate.macHost` when the suite's `paths` match the PR). `/codeo:doctor` checks local `PATH` command resolution only for `"host"` suites and checks `docker` on the gate row only when a `"container"` suite is configured. |
| `suites[].preflight` | no | none | Optional host prerequisite check command for a `"host"` suite (for example, `bash tools/shellcheck.sh --check-host`). Run from the trusted base branch by `codeo gate` (non-zero exits `4`, infrastructure, keeping the PR label) and checked by `/codeo:doctor`'s `gate` row. |
| `suites[].cacheDirs` | no | none | Optional list of safe repo-relative directory paths (no leading `/`, no `..`, no `.git`/`.codeo`) persisted across PR runs on `"macos"` workers under `${XDG_CACHE_HOME:-$HOME/.cache}/codeo-gate/<repo>/<suite>/` (exposed as `CODEO_GATE_CACHE_DIR` and symlinked when absent/untracked in the fresh PR checkout without leaking git working-tree state). |
| `skipGlobs` | no | none | Globs of changed files to ignore when deciding which suites run. |
| `tools` | no | none | Command names the dev container must provide, such as `["shellcheck", "python3"]`. Names only, no versions; an entry that is empty, is not a string, or holds whitespace or a `/` is not a command name, and `/codeo:doctor` shows the first one as JSON. In a dev container, `devcontainer-start.sh` lists a TODO for each listed name `command -v` cannot find, and `/codeo:doctor` fails the `tools` check for it; neither runs on a host or in an sbx sandbox. Add the tool to the Project toolchain section of `.devcontainer/Dockerfile` as well (see `docs/container-templates.md`). |
| `docsDir` | no | `docs` | The project's documentation folder. |
| `plansDir` | no | `docs/plans` | Where `/codeo:plan` saves plans, a path relative to the repository root. `scripts/review.sh` ignores an unsafe value and uses `docs/plans` instead; [the rule](review-engine.md#the-pr-review) is on the review-engine page. |
| `invariants` | no | none | The path of the project's invariants document. `/codeo:plan` reads it and `/codeo:qc` checks the change against it. |
| `modules` | no | none | Optional modules to switch on. Only `wiki` means anything; other entries are ignored. The `wiki` module means hand-written pages in the repository; it is separate from the `wiki.publish` key. |
| `wiki.publish` | no | `false` | Lets the wiki surface of `/codeo:docs` run, which refreshes the [generated user wiki](wiki.md). A JSON boolean. It is not the `wiki` entry of `modules`, which means hand-written pages in the repository. |
| `labelTypes` | no | `enhancement:feat`, `bug:fix`, `documentation:docs`; any other label gives `chore` | Maps an issue label to the type that starts its branch name. A `labelTypes` you write replaces the defaults whole. |
| `stacks` | no | none | Written by `/codeo:setup --stack`; read by nothing. It only records the stack names. |

</details>

<details>
<summary>Board and issues</summary>

| Key | Required? | Default | What it does |
|---|---|---|---|
| `board.owner` | yes, when `board` is set | none | The owner of the GitHub Projects board. |
| `board.gateProject` | yes, when `board` is set | none | The board's project number. `/codeo:init` starts only an issue whose card is in its Ready column. |
| `board.projects` | no | just `board.gateProject` | Every project number whose cards move as a workflow advances. |
| `board.statuses.backlog` | no | `Backlog` | The name of the board column for backlog. |
| `board.statuses.ready` | no | `Ready` | The name of the column for issues that may be started. |
| `board.statuses.inProgress` | no | `In progress` | The name of the column for issues being worked on. |
| `board.statuses.inReview` | no | `In review` | The name of the column for issues with a pull request open. |
| `board.statuses.done` | no | `Done` | The name of the column for finished issues. |
| `issue.priority` | no | off (only `true` turns it on) | `/codeo:issue` assigns one priority label (`priority: blocker`, `priority: high`, `priority: medium` or `priority: low`); `/codeo:doctor` checks the four labels exist. |
| `prune.keep` | no | `25` | How many of the newest archived dossiers `scripts/prune.sh` keeps; older ones are pruned only when triaged, cleanup-recorded and not linked from a page. |
| `triage.parkedDays` | no | `7` | Days without a pushed change after which `/codeo:triage` asks about a workflow in flight as parked. |

</details>

<details>
<summary>Environment and leases</summary>

| Key | Required? | Default | What it does |
|---|---|---|---|
| `resources[].name` | yes, per resource | none | The name of an exclusive resource, a lease two workflows cannot hold at once. |
| `resources[].paths` | no | none | Globs of the files that need the resource. `/codeo:plan` uses them to fill the `exclusive:` line of a plan's footprint, for every resource except the one named by `environment.resource`; for that one they only decide the `deploy=` line `scope.sh` prints, which says whether a change must be deployed. With no suites configured `scope.sh` prints no `deploy=` line, and `/codeo:implement` and `/codeo:qc` read the diff themselves. |
| `resources[].parameterised` | no | `false` | `true` makes the resource stand for `<name>:<suffix>` leases, never the bare name. The suffix is the path segment the first wildcard of the matching glob stands for. For example `{"name": "skill", "paths": ["skills/**", "tests/*-skill.test.sh"], "parameterised": true}` makes a plan that changes `skills/plan/SKILL.md` lease `skill:plan` and one that changes `skills/qc/SKILL.md` lease `skill:qc`, so the two run side by side. |
| `environment.resource` | no | none (no shared environment) | The resource that is the project's shared environment. `/codeo:implement` takes its lease at the first task that needs it; `/codeo:qc` releases it at a clear verdict, otherwise `/codeo:close` does. The `environment.hooks.*` commands run only for this resource. |
| `environment.hooks.start` | no | skipped | A command run first when the environment lease is taken; a non-zero exit refuses the lease. Read from committed `origin/<baseBranch>:.codeo/config.json` by default (`CODEO_ALLOW_WORKING_TREE_HOOKS=1` opts in to working-tree edits while developing hooks). The hooks can run more than once: when its holder takes the lease again, which `/codeo:qc` does when `deployed` fails for want of activation, it re-runs `start`, `preflight` and `activate`, and `/codeo:qc` runs `start` when `deployed` reports a stopped workload, so each must be safe to run twice. |
| `environment.hooks.preflight` | no | skipped | Run after `start`; a non-zero exit refuses the lease. |
| `environment.hooks.activate` | no | skipped | Run after `preflight`; a non-zero exit refuses the lease. |
| `environment.hooks.revoke` | no | skipped | Run when the lease is released or a take fails; a failure is ignored. |
| `environment.hooks.deploy` | no | none (`/codeo:implement` stops if a plan needs a deploy) | The project's deploy command; its last line of output is the deployed revision. |
| `environment.hooks.deployed` | no | none | A command that prints one tab-separated row per workload (name, revision, state, and optionally declared yes or no), for `/codeo:qc` to check. |
| `hooks.onLeaseChange` | no | none | A command run, without failing the workflow, after every lease change that reaches origin. Read from committed `origin/<baseBranch>:.codeo/config.json` by default (`CODEO_ALLOW_WORKING_TREE_HOOKS=1` opts in to working-tree edits). Top-level `hooks`, not under `environment`. |

</details>

<details>
<summary>Models and checks</summary>

| Key | Required? | Default | What it does |
|---|---|---|---|
| `models.subagent` | no | `sonnet` | The model every subagent of a workflow runs on in `claude` host mode; a hook refuses any other while a workflow is active. |
| `models.reviewer` | no | `opus` | The model of the Claude code reviewer in `/codeo:qc` (agy has its own `review.agy.model`), the one subagent allowed to differ. |
| `models.agy.subagent` | no | mapped from `models.subagent` (`flash`) | Optional Antigravity (`agy`) subagent model tier (`flash_lite`, `flash`, `pro`, `inherit`) enforced by `hooks/subagent-model.sh` in `agy` host mode. When unset, Claude tiers map automatically (`haiku`→`flash_lite`, `sonnet`→`flash`, `opus`→`pro`). |
| `models.agy.reviewer` | no | mapped from `models.reviewer` (`pro`) | Optional Antigravity (`agy`) QC reviewer model tier (`flash_lite`, `flash`, `pro`, `inherit`) enforced by `hooks/subagent-model.sh` in `agy` host mode. |
| `review.backend` | no | `agy` | Default headless backend for `scripts/review.sh`, `scripts/wiki.sh`, and `gate.prReview`: `agy` or `claude`. Overridden per call with `--backend <agy\|claude>`. |
| `review.allowPaths` | no | `[]` | Array of repo-relative path globs (e.g. `["tests/fixtures/*.pem", "docs/credentials-guide.md"]`) explicitly allowlisted past the pre-send sensitive-file denylist (`.env`, `.env.*`, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*credentials*`, `*.tfstate`, `*.tfstate.*`, `.netrc`, `.npmrc`) in `scripts/review.sh` and `scripts/wiki.sh`. Never exempts `.codeo/` or workflow dossiers. |
| `review.crossEngine` | no | `false` | Validated boolean key (if present), but repository config never authorizes cross-engine execution on its own: cross-engine calls (`agy` from `claude` host mode, or headless `claude` from `agy` host mode) require explicit user-local opt-in via `CODEO_CROSS_ENGINE=1` or `${XDG_CONFIG_HOME:-~/.config}/codeo/review.json` (`{"crossEngine": true}`). `CODEO_HOST_MODE` (`claude` or `agy`) overrides host-mode detection. |
| `review.agy.command` | no | `agy` | The command that runs agy, the Antigravity CLI, as an optional second reviewer; must be a bare executable name on `PATH` (paths containing `/` are forbidden). |
| `review.agy.model` | no | agy's own | The model agy runs, one of the names `agy models` lists, as a non-empty string. |
| `review.agy.effort` | no | agy's own | The effort agy applies: `low`, `medium`, `high`, `xhigh` or `max`, as a non-empty string. |
| `review.agy.timeout` | no | `600` | Seconds agy may run before it is stopped; a positive integer written as a JSON number (a quoted `"90"` is refused), or `review.sh settings` exits 2. |
| `review.agy.repoContext` | no | `false` | Whether codeo hands agy a copy of the committed tree at `HEAD` (without `.codeo`, symlinks and dossier-shaped files), which is sent to Google; the `map` and `pr` points send the copy whatever it says; agy is not confined to it either way (see [Limits](review-engine.md#limits)). `true` or `false`; anything else exits 2. |
| `review.agy.mapRepos` | no | `[]` | Local repositories, besides this one, that the `map` review point reads: each is exported at its committed `HEAD` (without `.codeo`, symlinks and dossier-shaped files) and sent to Google; a relative entry is resolved against this repository's root. `/codeo:init` runs the map from a scratch worktree of the new branch, so there every entry must be absolute; if any entry is relative, the whole map is skipped (nothing is sent) with `agy map not run: relative mapRepos entry <entry>`. It never turns the role on, and no other point sends them. A JSON list of non-empty strings; anything else exits 2, as do two entries with one directory name. Each entry must be the root of a git repository with at least one commit, and not this repository or another work tree of it; a missing directory, a subdirectory or plain directory, an entry without a commit, this repository or another work tree of it exits 1. |
| `review.agy.points.<point>.model` | no | `review.agy.model` | Per-point model override for one of the eight explicit points (`qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`, `pr`); a non-empty string, falling back to `review.agy.model` then agy's own default. Unknown point names or sub-keys exit 2 from `review.sh settings` and fail `/codeo:doctor`'s `config-keys` check. |
| `review.agy.points.<point>.effort` | no | `review.agy.effort` | Per-point effort override for one of the eight explicit points (`qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`, `pr`): `low`, `medium`, `high`, `xhigh` or `max`, falling back to `review.agy.effort` then agy's own default. |
| `review.claude.command` | no | `claude` | The command that runs headless `claude -p` as a read-only review backend (`review.sh --backend claude` or `review.backend: "claude"`). Must be a bare executable name on `PATH` (paths containing `/` are forbidden). |
| `review.claude.model` | no | claude's own | Optional model name passed as `--model` to `claude -p`. |
| `review.claude.effort` | no | claude's own | Optional effort passed as `--effort` (`low`, `medium`, `high`, `xhigh`, or `max`). |
| `review.claude.timeout` | no | `600` | Seconds headless `claude -p` may run before being stopped; positive integer JSON number. |
| `review.claude.repoContext` | no | `false` | Whether to export a copy of the committed tree at `HEAD` (without `.codeo`, symlinks, and dossier-shaped files) into the scratch directory for `claude -p`; `map` and `pr` always export it, `wiki` and `tests` never do. |
| `review.claude.mapRepos` | no | `[]` | Additional local git repository roots exported for `review.sh --backend claude` at the `map` point; same rules as `review.agy.mapRepos`. |
| `review.claude.points.<point>.model` | no | `review.claude.model` | Per-point model override for headless `claude -p` across the eight explicit points (`qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`, `pr`); a non-empty string, falling back to `review.claude.model` then claude's own default. |
| `review.claude.points.<point>.effort` | no | `review.claude.effort` | Per-point effort override for headless `claude -p` across the eight explicit points (`qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`, `pr`): `low`, `medium`, `high`, `xhigh` or `max`, falling back to `review.claude.effort` then claude's own default. |
| `gate.mode` | no | `github` | See [The local merge queue](gate.md). This is the repository's default; a person's own setting overrides it (see [gate](gate.md#switching-modes-per-user)), and the effective mode is the one below. `github` (recommended for multi-developer teams alongside GitHub Actions and GitHub Merge Queue) leaves merging to GitHub: the base branch's ruleset and the required checks decide. `local` makes the machine of anyone whose effective mode is `local` a gatekeeper: `codeo gate` validates and merges the pull requests labelled `gate.queueLabel`, one at a time, and the merging subcommands refuse unless the effective mode is `local`. Under `local` the gate posts the `codeo/gate` commit status on the pull request's head (see [the status and ruleset](gate.md#the-codeogate-status-and-ruleset)), and `scripts/rulesets.sh` / `tools/rulesets.sh` follow the committed value, not your own, preserving `required_approving_review_count` and `require_code_owner_review` in `default-branch.json` in both modes. Any other value is refused. `/codeo:doctor` prints its `gate` row when the effective mode is `local` (and a `fail` row for any value other than `github` or `local`). The seven `ruleset` rows follow the committed `gate.mode`, not your own setting: under both `github` and `local`, all ruleset checks (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`) and `commit-signing` remain active — under a committed `local`, `ruleset` checks `codeo/gate` (and optional `gate.appId` integration-id pinning) instead of `ci.requiredChecks`, and degrades gracefully to `unverified` (`ok` in plain text) only when GitHub returns HTTP 403 because rulesets are unavailable on a private GitHub Free plan (whereas `github` fails). The gatekeeper needs `flock`, `setsid` with `--wait` (util-linux 2.24 or later, so Linux only), `git`, `gh`, and `jq`, plus `docker` when any suite uses `runner: "container"`, `tar` (and `ssh`) when `gate.macMode` is not `off` and a `macos` suite is configured, and any host suite's declared `suites[].preflight` prerequisite; `timeout` or `gtimeout` bounds the Mac run. `/codeo:doctor` probes those tools and the Mac only on the host; inside a container it validates the settings and reports `host-only checks skipped inside a container`. |
| `gate.macHost` | no | none | The ssh host of a Mac worker that runs matched `runner: "macos"` suites on the trial commit; the Mac holds no credential and unpacks a fresh checkout per PR (persisting optional `suites[].cacheDirs` under `CODEO_GATE_CACHE_DIR`). A value that starts with `-` is refused. The default; a person's own setting overrides it (see [gate](gate.md#switching-modes-per-user)). The environment variable `CODEO_GATE_MAC_HOST` overrides both for one run. |
| `gate.macMode` | no | `required` when a Mac host is set, else `off` | `off` never uses the Mac; `advisory` records a Mac failure or an unreachable Mac and merges anyway; `required` blocks the merge on a Mac failure. Only ssh exit 255, a remote exit 3, a `timeout` exit 124 and a `timeout -k` KILL exit 137 count as infrastructure (the pull request is retried, exit 4); any other `mac-check` exit (and a `mac-check` script's own 3, 124, 137 or 255, mapped to 1 by `gate-mac.sh`), `127` and `143` included, is a failure of the pull request. `required` without a host is refused. The default; a person's own setting overrides it (see [gate](gate.md#switching-modes-per-user)). |
| `gate.linuxHost` | no | none | Optional remote Linux worker over ssh (`host`, `user@host[:port]`, or `pool` to auto-select the least-loaded healthy Linux worker from `pool.conf`) that runs matched `runner: "host"` and `runner: "container"` suites on the trial commit in parallel with `gate.macHost`; no credentials are sent (`scripts/gate-linux.sh`). A value starting with `-` is refused. Overridden per user via `codeo gate config set linuxHost` and per run via `CODEO_GATE_LINUX_HOST`. |
| `gate.linuxMode` | no | `optional` when `gate.linuxHost` is set, else `off` | `off` runs Linux suites locally on the gatekeeper; `optional` offloads Linux suites to `gate.linuxHost` and falls back cleanly to local execution if the worker (or pool) is offline or hits infrastructure failure (`exit 255/3/124/137`); `required` blocks the run with exit `4` (infrastructure, queue label kept) when the remote Linux worker is missing or unavailable. Overridden per user via `codeo gate config set linuxMode`. |
| `gate.prReview` | no | `off` | `off`, `advisory` or `required`: whether the gatekeeper runs the agy pull request review of the trial tree. Setting `advisory` or `required` is your standing consent to send that tree to Google. The review uses the `review.agy.*` settings of the gatekeeper's own config, never the pull request's, and any `review.*.command` containing a `/` is refused (exit 4). Under `required`, a validated blocking finding fails the pull request, and any other `review.sh` failure is infrastructure (exit 4, the label is kept, the pull request is retried). The default; a person's own setting overrides it (see [gate](gate.md#switching-modes-per-user)). |
| `gate.queueLabel` | no | `ready-to-merge` | The label that puts a pull request in the queue. The queue is served oldest first, and the head of the line blocks: a pull request stuck on exit 3 or 4 keeps its label and is retried every interval, which delays the ones behind it (refused pull requests, exit 2, are skipped). |
| `gate.gatekeeper` | no | unset | Optional GitHub login of the dedicated gatekeeper account. When set, `scripts/github.sh pr gate-status` and `scripts/gate.sh` (`gate_report_moved`) trust `<!-- codeo-gate -->` PR comments only from this login (case-insensitively); when unset, they require the comment author to hold `write`, `maintain`, or `admin` repository permission. |
| `gate.appId` | no | unset | Optional positive integer GitHub App `integration_id` pinned on the `codeo/gate` required status check in `.github/rulesets/codeo-gate.json` (applied and validated by `scripts/rulesets.sh` and `tools/rulesets.sh`, and verified by `/codeo:doctor` under committed `gate.mode: "local"`). Prevents arbitrary repository writers from spoofing `codeo/gate=success`. |
| `gate.requireApproval` | no | `true` if multi-dev `default-branch.json` has >= 1 approval and no `bypass_actors`, else `false` | Optional boolean requiring `reviewDecision == "APPROVED"` before `scripts/gate.sh` validates or merges a PR (and re-verified before merge). Defaults to `false` on solo repositories (such as when `default-branch.json` has an admin `pull_request` bypass or is absent) and `true` automatically on multi-developer repositories whose `default-branch.json` requires peer review with no bypass actors. While it is active, the [solo review bypass](gate.md#a-solo-repository-that-requires-a-review) is never used. |
| `gate.allowHostRunner` | no | `false` | Optional boolean explicitly opting in to `runner: "host"` suites when `gate.requireApproval` is active in a multi-developer repository. Even when set to `true`, `gate.sh` strips credentials with an `env -i` allowlist and emits a warning recommending `runner: "container"` or `gate.mode: "github"`. |
| `ci.requiredChecks` | no | `tests` and `qc-verdict` | The status checks the base branch's ruleset must require; `/codeo:doctor` checks them, and each one must be reported by a known app: `qc-verdict` must come from GitHub Actions (integration id 15368), and every other required check must be pinned to some integration id (a check with none can be satisfied by any status of its name); it also checks that the base branch requires a pull request with an approving review and code-owner review (except for a solo repository under the local gate, see [`ruleset-review`](troubleshooting.md#checks-from-codeodoctor)), refuses force-push and deletion, and has no actor bypass `always` or `exempt`, and that the branch prefixes codeo cuts (`chore/**` and one per `labelTypes` value) refuse force-push and deletion. With a single collaborator the owner cannot approve their own pull request, so give the repository admin role a `pull_request`-mode bypass on the pull-request rule, as `.github/rulesets/default-branch.json` does, or the owner is locked out. |
| `qc.requireDossier` | no | `false` | Boolean read by `scripts/qc-verdict.sh` strictly from the committed base branch (never from the PR head). When `true`, a PR that changes any non-exempt path without an archived `.codeo/done/<N>/qc.md` fails closed unless the PR author matches `qc.exemptActors` or every changed path matches `qc.exemptGlobs`. |
| `qc.exemptActors` | no | `[]` | Array of GitHub logins (matched case-insensitively against `--author` or `CODEO_PR_AUTHOR`, e.g., `["dependabot[bot]"]`) exempt from `qc.requireDossier`. Live dossiers still fail closed. |
| `qc.exemptGlobs` | no | `[]` | Array of repo-relative path globs (`*` within a folder, `**` across folders, `**/` optional directory prefix, e.g., `["docs/**", "CHANGELOG.md"]`). When every path changed by a PR matches `qc.exemptGlobs`, `qc.requireDossier` does not require an archived `qc.md`. |
| `clock.chat` | no | `summary` | What the clock prints in chat ([the clock](clock.md#the-settings)): `off` prints no clock table; `summary` prints nothing per step and the workflow summary once at `/codeo:close`; `step` also prints the compact table at every step. Anything else makes `clock.sh` stop with `clock.sh: clock.chat must be off, summary or step`. |
| `clock.comment` | no | `summary` | `summary` posts the workflow total, with its per-model Tokens table, on the issue at `/codeo:close`; `off` posts nothing, so `clock.sh compare` without `--file` skips that issue; anything else makes `clock.sh` stop with `clock.sh: clock.comment must be off or summary` ([the clock](clock.md#the-settings)). |
| `clock.stepTokens` | no | `false` | `true` adds the per-model Tokens table under the compact step table when `clock.chat` is `step`; a JSON boolean, anything else is refused ([the clock](clock.md#the-settings)). |
| `container.memory` | no | `4g` | Memory cap passed to `docker run --memory` for issue containers, as a positive size string such as `"8g"` or `"4096m"`. Read only from the committed base-branch `.codeo/config.json`. |
| `container.cpus` | no | unset | CPU cap passed to `docker run --cpus` for issue containers, as a positive number (e.g. `4` or `2.5`). |
| `container.shmSize` | no | unset | Shared-memory size passed to `docker run --shm-size` for issue containers (e.g. `"2g"`). |
| `container.ports` | no | none | Array of port mappings (`"[bind:][hostPort:]containerPort[/tcp\|udp]"`). Bare container ports bind to an ephemeral localhost port (`127.0.0.1::<port>`) so concurrent issue containers do not collide. Loopback 3-part specs (`127.0.0.1:...`, `[::1]:...`) need no opt-in; non-loopback 3-part specs (`0.0.0.0:...` or LAN IPs) require host privileged opt-in (`privileged.json` or `--allow-privileged`). |
| `container.envFile` | no | none | Safe repo-relative path to a gitignored local env file (no leading `/` or `-`, no `..`, no symlinks in any path component, canonical parent directory inside repository root) passed via `--env-file` when present in the host checkout. GCP variables are parsed with last-wins semantics (including leading whitespace and `CLOUDSDK_ACTIVE_CONFIG_NAME`). |
| `container.cacheVolumes[].name` | yes, per cache volume | none | Cache volume slug (`^[a-z][a-z0-9-]{0,30}$`); creates and shares `<codename>-cache-<name>-<owner>` across an owner's issue containers. |
| `container.cacheVolumes[].target` | yes, per cache volume | none | Absolute container mount path for the shared dependency cache volume (not `/` or `/workspaces`). |
| `container.dockerSocket` | no | `false` | Privileged boolean option mounting the host Docker socket (`/var/run/docker.sock`) with its GID for Testcontainers/builds. Read only from committed base-branch config and refused unless opted in on the host (`${XDG_CONFIG_HOME:-~/.config}/codeo/privileged.json` — mode `0600`, symlinks refused, keyed by lowercase `owner/name` as `true` or `{"allowAll":true}` / `{"dockerSocket":true,"devices":["/dev/kvm"],"mounts":["~/.config/gcloud"],"composeFile":true,"ports":["0.0.0.0:8080:8080"],"composePrivileged":true,"branchContainer":true}` — or `--allow-privileged`). |
| `container.devices` | no | none | Privileged array of `/dev/...` device pass-through specs (e.g. `["/dev/kvm"]`). Requires committed base-branch config and host opt-in. |
| `container.mounts[].source` | yes, per mount | none | Privileged host source path starting with `~/` or `/` (no `..` or `:`). Requires committed base-branch config and host opt-in; mounting GCP credentials also requires `cloud.gcp.allowedProjects`. |
| `container.mounts[].target` | yes, per mount | none | Absolute container mount path (not `/` or `/workspaces`). |
| `container.mounts[].readonly` | no | `false` (`true` for GCP mounts) | Boolean; when `true`, mounts the host path read-only (`:ro`). GCP config and service-account JSON mounts default to `true` when omitted. |
| `container.composeFile` | no | none | Privileged safe repo-relative path to a Docker Compose file read from the committed base branch; requires host opt-in (`privileged.json` or `--allow-privileged`), runs with an isolated empty `--project-directory`, and rejects dangerous directives (`privileged: true`, `network_mode: host`, `pid: host`, `ipc: host`, `cap_add`, `devices`, and host bind mounts / `type: bind`) unless `{"<owner/repo>": {"composePrivileged": true}}` is explicitly set in `privileged.json`. `codeo issue` starts isolated per-issue sidecars (`docker compose -p <container> up -d`) on `<container>_default`, and `codeo rm` / `codeo done` tears them down cleanly. |
| `cloud.gcp.allowedProjects` | no | none | Array of allowed GCP dev/sandbox project IDs (6–30 lowercase letters, digits, hyphens). Checked fail-closed by host launch (when mounting `~/.config/gcloud`, service-account JSON keys, or injecting GCP vars via `envFile`), container start (`.devcontainer/scripts/gcp-guard.sh`, resolving unset `origin/HEAD` via `git ls-remote --symref origin HEAD` rather than working-tree `baseBranch`), and `/codeo:doctor` (`cloud-gcp`). |
| `workspace.runtime` | no | `container` | Default issue workspace runtime (`"container"` or `"worktree"`). Overridden per command with `--runtime container\|worktree` (or `--container` / `--worktree`) on `codeo issue` and `codeo go`. Note: `codeo-serve.sh` refuses remote `start-worktree` requests unless `allow_start_worktree=1` is explicitly added to `serve.conf` on the host. Issue containers and sandboxes build `.devcontainer/Dockerfile`, stage `.devcontainer/scripts/*`, and read `.sbx/claude-image` from committed `origin/<base>` by default unless opted in via `--allow-branch-container`, `CODEO_ALLOW_BRANCH_CONTAINER=1`, or `{"<owner/repo>": {"branchContainer": true}}` in `privileged.json`. |
| `workspace.capabilities` | no | none | Optional array of required pool host capability tags (`^[a-z][a-z0-9_-]{0,23}$`, e.g. `["macos","xcode","ios"]`). Issue starts route only to pool hosts tagged with all listed capabilities (overridden by `--caps`). |
| `team.org` | no | none | GitHub Organization login backing `team.roles.<role>.team` lookups in `scripts/authz.sh` and `scripts/doctor.sh --team`. Read strictly from `origin/<baseBranch>:.codeo/config.json`; when the entire `team` block is absent, single-developer and unconfigured repositories continue with zero breaking changes. |
| `team.roles.<role>.team` | no | none | GitHub Org team slug (`<slug>` under `team.org`, or `<org>/<slug>`) for each of the four roles (`owner`, `sde`, `sdet`, `stakeholder`). `scripts/authz.sh` verifies active GitHub Org Team membership and minimum repository permission (`owner`: `admin`; `sde`/`sdet`: `write`; `stakeholder`: `read`/`triage`), failing closed on unauthorized actions or unreadable GitHub responses. Per-session lookups are cached under `<git-dir>/codeo-authz-cache/` for `CODEO_AUTHZ_CACHE_TTL` seconds (default `60`; set `0` to disable). |
| `team.roles.<role>.users` | no | none | Optional array of GitHub logins as an explicit fallback for non-org personal repositories; `scripts/authz.sh` still verifies each login's live GitHub repository permission tier, and `scripts/doctor.sh` emits a warning that server-side `Triage` and team `CODEOWNERS` require a GitHub Organization. |
| `team.guards.readyApprovers` | no | `["owner"]` | Array of roles allowed to move issues to `Ready` via `scripts/board.sh set <N> ready` when `team` is configured. |
| `team.guards.releaseApprovers` | no | `["owner"]` | Array of roles allowed to run `/codeo:release`, `scripts/release.sh`, or `codeo release` when `team` is configured. |
| `team.guards.qaSignoffRoles` | no | `[]` | Optional array of roles (e.g. `["sdet"]`) required to hold a fresh `APPROVED` review on the release PR head commit before `scripts/release.sh` merges and publishes. |
| `team.guards.envLeases` | no | non-stakeholder roles (`["owner", "sde", "sdet"]`) | Map from resource name (exact name, parameterised prefix, or `*`) to allowed role arrays enforced by `scripts/intake.sh lease take` and `lease steal`. |

</details>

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
