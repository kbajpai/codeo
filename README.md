# codeo

**Take a GitHub issue to a merged pull request in six steps, with a written record of each one.**

[![ci](https://github.com/kbajpai/codeo/actions/workflows/ci.yml/badge.svg)](https://github.com/kbajpai/codeo/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/tag/kbajpai/codeo?label=release&sort=semver)](https://github.com/kbajpai/codeo/tags)

codeo is an agent-workflow plugin for Claude Code and `agy` (the Antigravity CLI), for engineers who work from GitHub issues. It carries a piece of work from issue to merged pull request through six steps (issue, init, plan, implement, QC and close) and keeps a dossier of each step in the repository, so the next step, and you, can read what was decided. It needs bash 4.3 or later, `jq`, `git`, `gh` and `claude` or `agy`, and a GitHub repository to work in. It is unrelated to SYSGO's CODEO IDE and to GoCodeo.

## How it works

```mermaid
flowchart LR
  I["/codeo:issue<br/>issue.md"] --> N["/codeo:init<br/>init.md"]
  N --> P["/codeo:plan<br/>plan.md"]
  P --> M["/codeo:implement<br/>implement.md"]
  M --> Q["/codeo:qc<br/>qc.md"]
  Q -->|clear| C["/codeo:close<br/>close.md"]
  Q -->|findings| M
  Q -->|plan is wrong| P
  C -->|review feedback or conflict| M
  C -->|merged| D(["archived in .codeo/done/N"])
```

Each step owns one file under `.codeo/<N>/`, its dossier, and ends by telling you the one command to run next. A step that was interrupted runs again and carries on from its dossier and from GitHub.

Several engineers can work one repository at once. Each issue has one owner, checked at every step, and a claim on origin stops a second `/codeo:init` on an issue that is taken. The project's branch rulesets must not block `codeo-claim/**` or `codeo-live/**`, which codeo writes itself; `/codeo:doctor` checks it as `ruleset-claims`. See [Parallel workflows](docs/handoff.md#parallel-workflows) and, for a teammate on a newer codeo, [Version skew](docs/updating.md#version-skew). With a host service, `/codeo:init` in the home container can also start each issue's container on the host, or on a pool of hosts (see [setting up](docs/setting-up.md#running-on-the-host)).

## Quick start

```bash
curl -fsSL https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh | bash
```

`install.sh` is the single install command: it installs the `codeo` host command, its man page, completions and helper scripts, and, when `claude` or `agy` is on the host, the codeo and superpowers plugins. One of the two CLIs is enough; `--engine claude|agy|both` chooses which gets the plugins. [Installing](docs/installing.md) lists its options. It refuses to replace another project's `codeo` command at `~/.local/bin/codeo` (exit 1, nothing installed) and says to run `--plugin-only` for the plugins, or `--replace-command` when the replacement is meant.

1. Restart Claude Code or `agy`, so the new session lists the codeo commands.
2. In your project, run `/codeo:setup`, then `/codeo:doctor` until every check passes.
3. File your first issue with `/codeo:issue`.
4. Run `/codeo:init #<N>`, then `/codeo:plan`, `/codeo:implement` and `/codeo:qc`; each hands off to the next.
5. Run `/codeo:close`, merge the pull request it opens on GitHub, and run `/codeo:close` again to finish.
6. If something stops, find its message in [Troubleshooting](docs/troubleshooting.md).

Starting from a bare machine with none of these tools? Follow the [quick start from a bare host](docs/quickstart.md).

## Documentation

<a id="contents"></a><a id="start-here"></a><a id="more-documentation"></a>

| Page | What it covers |
|---|---|
| <a id="requirements"></a><a id="installing"></a>[Installing](docs/installing.md) | Requirements, the install command and its options, a project-scope install |
| <a id="setting-a-project-up"></a>[Setting a project up](docs/setting-up.md) | `/codeo:setup`, `/codeo:doctor`, running on the host, adopting codeo with containers |
| <a id="your-first-workflow"></a>[Your first workflow](docs/first-workflow.md) | The six steps in order, what each reads, writes and commits |
| <a id="configuration"></a>[Configuration](docs/configuration.md) | Every key of `.codeo/config.json` |
| [Team security & RBAC](docs/team-security.md) | ~10-person team setup, fine-grained PATs, no-git intake, `offboard.sh`, and 2-user red-team checklist |
| <a id="troubleshooting"></a>[Troubleshooting](docs/troubleshooting.md) | A refused skill, a stuck lock, every `/codeo:doctor` check, installing and the pin |
| <a id="updating"></a>[Updating](docs/updating.md) | Updating, replacing and restoring codeo, moving a project's pin, `codeo update` |
| <a id="uninstalling"></a>[Uninstalling](docs/uninstalling.md) | Removing codeo for you, for a project, or from the machine |

More: [`docs/skills.md`](docs/skills.md) (each skill), [`docs/extension-points.md`](docs/extension-points.md) (overlay files), [`docs/dossier.md`](docs/dossier.md) and [`docs/handoff.md`](docs/handoff.md) (the dossier and hand-off protocols), [`docs/clock.md`](docs/clock.md) (where a run's time and tokens went, and the machine comparison), [`docs/review-engine.md`](docs/review-engine.md) (agy as an optional second reviewer), [`docs/wiki.md`](docs/wiki.md) (the generated user wiki), [`docs/home-checkout.md`](docs/home-checkout.md) (the home checkout and role guard), [`docs/container-templates.md`](docs/container-templates.md) (the dev container and sandbox files), [`docs/gate.md`](docs/gate.md) (the local merge queue, `codeo gate`), [`docs/quickstart.md`](docs/quickstart.md) (from a bare host to `codeo home`), [`docs/skills-inventory.md`](docs/skills-inventory.md), [`docs/release-checklist.md`](docs/release-checklist.md), [`.devcontainer/README.md`](.devcontainer/README.md) (the dev container, roles and the `codeo` host command) and [`CHANGELOG.md`](CHANGELOG.md).

## The skills

| Skill | Purpose |
|-------|---------|
| [`/codeo:issue`](docs/skills.md#issue) | Turn a raw idea or finding into a well-formed GitHub issue through a question-and-answer pass |
| [`/codeo:init`](docs/skills.md#init) | Start work on a Ready issue: claim the branch, write its dossier, optionally a context map from agy, take the lock, hand off to plan |
| [`/codeo:plan`](docs/skills.md#plan) | Explore, ask, and document a change as a reference doc or implementation plan, and check its footprint against every other workflow in flight |
| [`/codeo:implement`](docs/skills.md#implement) | Execute the approved plan task by task through the superpowers execution skills, optionally blind spec tests from agy, deploy to a shared environment under its lease when the plan needs it, build, and hand off to QC |
| [`/codeo:qc`](docs/skills.md#qc) | Check the build, the suites, the criteria, the documentation and an independent review by Claude, by agy or by both on request ([the second reviewer](docs/review-engine.md)), read what the environment runs, and route forward or back |
| [`/codeo:close`](docs/skills.md#close) | Open the pull request, wait for the merge, route review feedback, a conflict with the base branch or a moved base back, verify the merge, clean up and release the lock; also the way to stash or abandon a workflow |
| [`/codeo:triage`](docs/skills.md#triage) | Find the loose ends development left behind and route them to issues |
| [`/codeo:cleanup`](docs/skills.md#cleanup) | Print the commands that remove finished issues' containers; it proves each one first and runs nothing; tell it which removals you did and it stops listing them |
| [`/codeo:meta`](docs/skills.md#meta) | Show the live facts of this container, sandbox or checkout (runtime, memory, checkout, workflow lock, codeo pin and, in a container or sandbox, image freshness), then the record of the host that created it (machine, OS, CPUs, memory, engine and network; on a host checkout the host's own facts read live), with `--verbose` for developer context; it stores nothing |
| [`/codeo:docs`](docs/skills.md#docs) | Refresh the docs, man pages and GitHub wiki: docs and man changes arrive as a pull request, wiki pages are written from the docs with agy, and nothing is pushed before your yes to the diff; the wiki needs `wiki.publish` ([the generated wiki](docs/wiki.md)) |
| [`/codeo:release`](docs/skills.md#release) | Cut and publish a release of `codeo` without a release issue: refreshes docs/man and pins, prepares and gates the release PR, pauses once for final approval, then merges, publishes, cleans up, and refreshes the GitHub wiki (same runner as `codeo release`) |

[`/codeo:setup`](docs/skills.md#setup) writes `.codeo/` with a starter `config.json` and creates `docs/plans/`; [`/codeo:doctor`](docs/skills.md#doctor) checks the whole set-up and reports every failure.

## Contributing

Working on codeo itself (the dev container, the tests, the dossier checker): see [`CONTRIBUTING.md`](CONTRIBUTING.md). A change that belongs in the changelog adds its entry as `changelog.d/<N>.md`, where `<N>` is the issue number; `CHANGELOG.md` is edited only by `bash tools/changelog.sh assemble` at release time.
