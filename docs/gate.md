# The local merge queue

[README](../README.md)

> **Status:** current. `codeo gate` is the optional local merge queue: this page is the authority on its settings, its exit codes, what it does on a pull request, and what it trusts.

`codeo gate` turns one machine of yours, the gatekeeper, into a serialized merge queue. For one pull request at a time it makes a fresh trial merge with `origin/main`, runs the checks on it, optionally runs the tests on a Mac too and asks agy for a review, and then merges the pull request with a squash. It never pushes to `origin`; every GitHub write goes through `gh`.

## Contents

| Section | What it covers |
|---|---|
| [What it is and why](#what-it-is-and-why) | The private-repository cost and the serialized trial merge |
| [Requirements](#requirements) | The gatekeeper and the optional Mac |
| [Setting it up](#setting-it-up) | `gate.mode`, the keys, `codeo gate status`, the doctor row |
| [Switching modes, per user](#switching-modes-per-user) | Your own mode, the user file, several people on one repository, a solo repository that requires a review |
| [Running it](#running-it) | Each subcommand, the exit codes, what each outcome does on the pull request |
| [The codeo/gate status and ruleset](#the-codeogate-status-and-ruleset) | The commit status, the required check, turning it on, switching modes for the repository |
| [What runs from where](#what-runs-from-where) | Which copy of each script runs, and who may queue a pull request |
| [The Mac](#the-mac) | What is sent, what counts as infrastructure |
| [Remote Linux worker](#remote-linux-worker) | Offloading Linux suites (`gate.linuxHost`, `gate.linuxMode`, `pool` auto-selection) |
| [The agy review](#the-agy-review) | The standing consent |
| [The queue](#the-queue) | Order, head-of-line blocking |
| [Running it under systemd](#running-it-under-systemd) | A `.service` and a `.timer` for `codeo gate next` |
| [Turning off the GitHub workflows](#turning-off-the-github-workflows) | Not done by the gate |
| [First run](#first-run) | What has been run on real hardware, and what has not |

## What it is and why

On a private repository on GitHub Free, Actions minutes are limited and a branch ruleset is not available, so nothing on GitHub keeps `main` green there. The gate does that work on your own hardware, at no minutes cost. It serializes: a run takes a lock, so within one clone two pull requests are never validated against the same `origin/main` at once (the lock lives under that clone's git directory, so two clones, or two machines, are not serialized, and the final re-check before the merge only narrows that window), and each is merged only after it has been tried on a merge with the `origin/main` it will land on.

```mermaid
flowchart TD
  A["gate.sh run N"] --> B{"effective gate mode local, or --dry-run?"}
  B -- no --> X2["exit 2"]
  B -- yes --> C{"flock -n"}
  C -- busy --> X75["exit 75"]
  C -- held --> D["gh pr view; trust check"]
  D -- refused --> X2
  D --> P["post codeo/gate pending (not under --dry-run)"]
  P --> E["fetch origin main and the PR head; two worktrees; trial merge"]
  E -- conflict --> F["exit 1: post failure, label off, comment (none under --dry-run)"]
  E --> G["qc-verdict (plugin copy), then scope.sh selects matching suites[]"]
  G -- fail --> F
  G --> H["host & container suites  ||  macos suites (only when paths match & macMode != off)"]
  H --> I["agy review if gate.prReview is not off"]
  I -- fail --> F
  I --> J{"head or origin/main moved?"}
  J -- yes --> X3["exit 3: post pending (not under --dry-run), label kept"]
  J -- no --> S["post codeo/gate success (not under --dry-run or --no-merge)"]
  S --> K["gh pr merge --squash --delete-branch --match-head-commit<br/>(with --admin for the solo review bypass)"]
  K --> L["proof comment; exit 0"]
```

The queue alone is not a merge lock on GitHub. The trial merge and the squash merge are the same tree only while `origin/main` and the pull request head are unchanged, so the run re-fetches `origin/main` and re-reads the head immediately before merging and exits 3 if either moved. `--match-head-commit` pins only the pull request head: GitHub offers no way to pin the base, so `origin/main` moving between that final re-check and GitHub performing the squash is not caught, and that short window is accepted. Where the repository's plan allows rulesets, the `codeo-gate` ruleset requires the `codeo/gate` status on the base branch, with no bypass actor, so GitHub refuses to merge a head that has no `success` status, by hand or otherwise (see [The codeo/gate status and ruleset](#the-codeogate-status-and-ruleset)). Without that ruleset a person merging by hand bypasses the queue. Multi-developer teams are strongly recommended to use `gate.mode: "github"` with GitHub Actions and GitHub Merge Queue instead of running untrusted PR code on a shared local gatekeeper. How `/codeo:doctor` judges the base branch's rulesets follows the committed `gate.mode` of the repository, not a person's own setting: all ruleset rows (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`) and `commit-signing` remain active in both modes, with a committed `local` checking `codeo/gate` (and optional `gate.appId` integration-id pinning) on the `ruleset` row and degrading to ⚠️ (`unverified`) only when GitHub returns HTTP 403 because rulesets are unavailable on a private GitHub Free plan.

## Requirements

The gatekeeper is a Linux machine with:

- `flock` and `setsid` (util-linux; Linux only); `setsid` must support `--wait` (util-linux 2.24 or later), and the gate refuses to run with exit 2 when `setsid --wait true` fails,
- `git`, `gh` (logged in as someone who may merge and may write commit statuses) and `jq`, plus `openssl` when `gate.appId` is set,
- `docker`, only when at least one suite uses `runner: "container"`,
- any host suite's declared `suites[].preflight` prerequisite (for example, `bash tools/shellcheck.sh --check-host`; a failure exits 4 without touching the PR and `/codeo:doctor` reports it on the `gate` row; projects with no shellcheck preflight do not need `shellcheck` installed; `kbajpai/codeo` runs its Linux suites in the container runner, so its gatekeeper needs `docker` and no host `shellcheck`),
- `tar` and `ssh`, only when `gate.macMode` or `gate.linuxMode` is not `off` (the gate refuses to run with exit 2 without `tar`), and `timeout` or `gtimeout`, optional there; `/codeo:doctor` probes only the tools required by the project's configured runners/suites. These probes, suite preflights, and the `ssh` check describe the machine that runs `codeo gate`, so inside a dev container or sandbox (`/.dockerenv`, `/run/.containerenv` or the sandbox marker) the row validates the settings and the user file, and fails on a bad one, but skips every probe and prints ⚠️ (`ok` in plain text) with `host-only checks skipped inside a container`; run `/codeo:doctor` on the host for the full check.

The Mac, only if you configure a `runner: "macos"` suite and `gate.macMode` is not `off`, needs `git`, `flock` (Homebrew: `brew install flock`), bash 4.3 or later (Homebrew: `brew install bash`), any toolchain your macOS suite runs (for example Xcode), and an SSH key the gatekeeper can log in with. It holds no GitHub credential and unpacks a fresh checkout for every PR; optional `suites[].cacheDirs` persist under `${XDG_CACHE_HOME:-$HOME/.cache}/codeo-gate/<repo>/<suite>/` (exported as `CODEO_GATE_CACHE_DIR`) without leaking git working-tree state between PRs. A PR whose changed files do not match any `macos` suite's `paths` skips SSH dispatch completely.

## Setting it up

Put the keys in `.codeo/config.json` under `gate` (the full table is in [Configuration](configuration.md)):

```json
{ "gate": { "mode": "local", "macHost": "mini", "macMode": "advisory", "prReview": "off", "queueLabel": "ready-to-merge" } }
```

- `gate.mode`: `github` (the default) or `local`; the repository's default, which your own setting overrides (see [Switching modes, per user](#switching-modes-per-user)). `run` (without `--dry-run`), `next` and `watch` refuse with exit 2 unless the effective mode is `local`; `--dry-run`, `queue`, `unqueue`, `status` and `settings` always work (and `queue`, `unqueue` and `status` need only `gh`, `git` and `jq`, not Linux-only `flock`/`setsid` or `tar`, so they work on macOS and in dev containers).
- `gate.macHost`, `gate.macMode` (`off`, `advisory`, `required`; the default is `required` when a Mac host is set and `off` otherwise), `gate.linuxHost`, `gate.linuxMode` (`off`, `optional`, `required`; the default is `optional` when a Linux host is set and `off` otherwise), `gate.prReview` (`off`, `advisory`, `required`), `gate.queueLabel`.
- `gate.macHost`, `gate.macMode`, `gate.linuxHost`, `gate.linuxMode` and `gate.prReview` are likewise defaults that your own setting overrides. `CODEO_GATE_MAC_HOST` overrides `macHost` and `CODEO_GATE_LINUX_HOST` overrides `linuxHost`, yours and the repository's, for one run.

Check the setup with `codeo gate status`, which prints the effective settings, who holds the lock and what is queued, and with `/codeo:doctor`, whose `gate` row appears when the effective mode (your own, else `gate.mode`) is `local`, and prints as `fail` for an invalid mode value (any value but `github` or `local`), an unusable user file, or a multi-developer repository (`gate.requireApproval` active) using `runner: "host"` without `gate.allowHostRunner: true`; inside a container or sandbox it prints ⚠️ (`ok` in plain text) with `host-only checks skipped inside a container`, because the gatekeeper's tools and the Mac belong to the host. With the committed `gate.mode` `local`, `/codeo:doctor` keeps all ruleset checks active (`ruleset` verifies `codeo/gate` and optional `gate.appId`, while `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`, and `commit-signing` remain enforced, degrading to `unverified` only on GitHub Free private-repository HTTP 403 responses).

## Switching modes, per user

`gate.mode` in `.codeo/config.json` is the repository's default. Each person can override it for themselves, on their own machine, without touching the repository. The settings live in `$XDG_CONFIG_HOME/codeo/gate.json`, or in `$HOME/.config/codeo/gate.json` when `XDG_CONFIG_HOME` is unset, empty or not an absolute path (a relative one is ignored, so the file never lands inside a checkout). The file is a JSON object with one entry per repository, keyed by the lowercase `<owner>/<name>`:

```json
{ "acme/widgets": { "mode": "local", "macHost": "mini", "macMode": "advisory", "prReview": "off" } }
```

The seven per-user keys are `mode`, `macHost`, `macMode`, `linuxHost`, `linuxMode`, `prReview` and `appKeyFile`. The first six take the same allowed values as their `gate.*` namesakes; `appKeyFile` is per-user only (an absolute path to the gatekeeper's GitHub App private key, never stored in `.codeo/config.json` and omitted from `settings` and `status` output so the key location never appears in logs). `queueLabel` stays repository-wide, because the label is a hand-over between people. The file is created with mode `0600`. The `codeo/` directory is created with mode `0700` when it does not exist, and an existing directory keeps its mode. The entry for another repository is never changed.

| Command | What it does |
|---|---|
| `codeo gate config set <key> <value>` | Validates the value as `.codeo/config.json` would and stores it for this repository. |
| `codeo gate config unset <key>` | Removes your setting, so the repository's value (or the default) applies again. |
| `codeo gate config get <key>` | Prints your own value for the key (exit 0), or nothing and exit 1 when you have none. |
| `codeo gate config show` | Prints your own settings for this repository. |
| `codeo gate settings --sources` | Prints the effective settings with where each came from. `codeo gate status` shows the same sources beside each value. |

To become a gatekeeper, run `codeo gate config set mode local`, and add `macHost` and `macMode` for a Mac. To go back, run `codeo gate config unset mode` (or `codeo gate config set mode github`). Nothing else changes: the repository's file is not edited, so nothing is committed. `config set` and `config unset` refuse a `gate.json` that is a symbolic link, naming the link and its target, and change nothing: edit the target, or remove the link. `config get` and `config show` follow the link.

Each setting comes from one of four sources, shown beside it by `--sources` and `status`:

- `env`: `CODEO_GATE_MAC_HOST` (for `macHost`) or `CODEO_GATE_LINUX_HOST` (for `linuxHost`), for one run.
- `user`: your own setting.
- `repo`: `gate.*` in `.codeo/config.json`.
- `default`: the built-in default. A `macMode` that is derived (`required` with a host, else `off`) or a `linuxMode` that is derived (`optional` with a host, else `off`) has the source `default`.

```mermaid
flowchart TD
    A[gate.sh / doctor.sh start] --> B{CODEO_GATE_MAC_HOST set,<br/>for macHost only?}
    B -- yes --> M[macHost = env, source env]
    B -- no --> C{key in your user file<br/>for owner/name?}
    C -- yes --> U[value = user, source user]
    C -- no --> D{key in .codeo/config.json gate.*?}
    D -- yes --> R[value = repo, source repo]
    D -- no --> F[built-in default, source default]
    U --> V[validate with the same rules]
    R --> V
    F --> V
    M --> V
```

For `mode`, `macMode` and `prReview` the order is your own setting, then `gate.*`, then the default. For `macHost` it is `CODEO_GATE_MAC_HOST` (one run), then your own, then the repository's. The label is the repository's, then the default. Every value is validated by the same rules whatever its source, so a bad value in your own file is refused as a bad repository value is.

If the user file cannot be used, `codeo gate` says so and names the file. Invalid JSON, or the wrong shape (the root, or this repository's entry, is not an object), makes every `config` verb exit 2 and leaves the file untouched: edit or delete it. A key that is present but not a non-empty string (`""`, a number, `null`) is repaired with `codeo gate config unset <key>`. A non-empty string that is not an allowed value (`"mode":"bogus"`) is reported by `config get`, `config show`, every gate command and `/codeo:doctor` as `user settings <file>: gate.mode must be …`, naming the user file and not `.codeo/config.json`; repair it with `codeo gate config unset <key>` or `codeo gate config set <key> <valid>`.

### Several people on one repository

Each person's mode is their own: one person can be the gatekeeper in `local` mode while another stays in `github` mode, on the same repository.

With `codeo-gate` active (the repository's committed `gate.mode` is `local` and `apply` has run), nobody merges by hand: only a head the gate has passed can be merged, so a person in `github` mode queues the pull request for the gatekeeper too. `codeo gate queue` works in either mode.

```mermaid
sequenceDiagram
    participant A as alice (mode local)
    participant GH as GitHub
    participant B as bob (mode github)
    B->>GH: opens a pull request
    B->>GH: codeo gate queue (adds ready-to-merge)
    A->>GH: codeo gate run posts codeo/gate pending
    A->>A: validates the trial merge
    A->>GH: posts codeo/gate success
    A->>GH: gh pr merge
```

With `codeo-gate` disabled (the committed `gate.mode` is `github`), one person can still be a gatekeeper through their own setting:

- GitHub CI runs for every pull request, because the gate never edits the workflows. The gate's merge call succeeds only once GitHub has the required checks, or when the account may bypass them.
- A person in `github` mode merges by hand, or applies `ready-to-merge` to hand a pull request to the gatekeeper.
- The `ready-to-merge` label is the explicit hand-over to any gatekeeper.
- The lock is per clone, so two gatekeepers are not serialized: a pull request validated by one can move `origin/main` under the other, which the final re-check then reports (exit 3).
- The file is per person per machine, so a fresh clone or an issue container starts from the repository default until you set your own mode there.

### A solo repository that requires a review

An author cannot approve their own pull request, so on a repository where one person can push, a required review is never satisfied. On such a repository a merging run (`run` without `--dry-run` or `--no-merge`, `next`, `watch`) merges with `gh pr merge --admin`, and only when every condition holds:

| Condition | What refuses |
|---|---|
| The review is only missing | A `reviewDecision` of `CHANGES_REQUESTED`, or a pull request targeting another base. (A head that moved away from the run's commit exits 3 as a moved head, not a refusal.) |
| No team | A `team` in `.codeo/config.json` that is not `null`. |
| `gate.requireApproval` is off | It is active (see [Configuration](configuration.md)). |
| Solo | The collaborators list does not hold exactly one user (not a bot) with push access. |
| The review rules can be bypassed | A review ruleset is one whose pull request rule demands a review (an approval count above 0, code-owner review, last-push approval or required reviewers); a rule that only requires a pull request is not one. No ruleset on the base branch is a review ruleset (a review required by classic branch protection alone is refused), or any review ruleset cannot be bypassed by the account; or classic branch protection is enabled with administrators included (`enforce_admins`) and requires a review (approving review count above 0, code-owner review or last-push approval), which `--admin` cannot skip. |
| The bypass skips nothing unchecked | A ruleset the account can bypass holds a rule other than pull request, required status checks, non-fast-forward or deletion; or its status-check rule requires an up-to-date branch; or its pull request rule does not allow squash merges. |
| `codeo/gate` stays required | No ruleset on the base branch requires it, or one that does has a bypass actor. |
| No open review thread | Any unresolved thread. |
| Required checks passed | A required check other than `codeo/gate` (from the rulesets, classic branch protection, or GitHub's own required mark on the pull request) has not reported on the head, or its newest run did not pass. Check runs are judged by the newest run (highest `id` / `databaseId`) per `(name, app)` — so an older `cancelled` or `failure` run superseded by a newer passing run does not refuse — and pass on `success`, `skipped` or `neutral` (matching GitHub's required status check semantics); any other conclusion or a pending run refuses. Commit statuses pass only on `success`. A check pinned to an app, by a ruleset or by classic branch protection, must be reported by a check run of that app. |

The conditions are read from GitHub each time they are checked. Anything from GitHub that cannot be read (an API error, a 403, a missing field, truncated pagination or a GraphQL error) ends as an infrastructure failure (exit 4 in `codeo gate`, keeping the queue label so `next` stops rather than skipping the pull request; error in `codeo release`), never as a review refusal. Reading a ruleset's bypass list or classic branch protection takes an account with admin access. Required CI checks must have succeeded before the run starts, because the first check comes before any gate runs.

```mermaid
flowchart TD
  A[merging run] --> B{reviewDecision}
  B -- unreadable --> I[infra failure, exit 4]
  B -- head moved --> X[moved, exit 3, pending]
  B -- APPROVED or empty --> M[merge without --admin]
  B -- CHANGES_REQUESTED --> R[refuse, exit 2]
  B -- REVIEW_REQUIRED --> C{solo, no team, requireApproval off,<br/>admin bypass, no classic enforce_admins review,<br/>codeo/gate not bypassable, no open thread,<br/>newest required checks passing}
  C -- unreadable --> I
  C -- head moved --> X
  C -- no --> R
  C -- yes --> S[re-read base and head; merge with --admin, record it]
```

A run checks at three points: before the first status write; again with the base branch's config, before any pull request code runs; and just before posting `success` and merging. A merge that GitHub refuses for a moment is checked again before each retry. Immediately after each pre-merge or retry bypass check succeeds, the gate re-reads `origin/main` and the pull request head so a commit that landed on the base or head while the bypass check ran is never merged over (exit 3, `pending` and the re-validation comment). A head that moves during the bypass check itself likewise exits 3 with `pending` and the re-validation comment. The proof comment of a merge that used the bypass names the only user with push access. A pull request with an empty `reviewDecision` needs no bypass and is merged without reading any of the above.

A refusal exits 2, keeps the queue label and posts no comment. Before the first status write it writes no status; after it, `codeo/gate` becomes `error` with the reason. An unreadable GitHub answer exits 4, keeps the queue label, and stops `next` instead of skipping the pull request (after the first status write, cleanup sets `codeo/gate` to `error`). Under `gate.requireApproval`, the re-check of the head and `origin/main` also reads the approval, and refuses a withdrawn one itself (exit 2): before `success` it leaves `codeo/gate` `pending`, and before a retried merge, after `success`, it leaves `error` with `run stopped before the merge; not merged`. A withdrawal that one of the three checks above sees first is refused as theirs are. `next` and `watch` skip a pull request that would be refused, and also judge a pull request awaiting review by the freshly fetched base branch's config, so a checkout that is behind does not pick it again and again. `--dry-run`, `--no-merge` and `codeo gate queue` run none of these checks.

`codeo release` applies the same guard, because GitHub applies an admin's bypass to its REST merge without being asked. It reads the config from the base branch. It checks before the full gate run, again after you approve, and before each retried merge, re-reading `origin/<base>` and the release branch head after each post-approval or retry bypass check (exiting 3 if either moved). The effective gate mode is read before the gate run and again after approval: when it is `github`, release does not ask for `codeo/gate`; when it cannot be read (a failed `settings` call yields no mode), `codeo/gate` stays required. The shipped gate validates a release only in `local` mode: a release that is already in `github` mode runs the first check and then fails at the gate step, unless the release's gate command is overridden. A change to `github` after the gate step has read the mode is picked up by the read after approval. The release summary shows the bypass, and a release that comes to need a bypass the summary did not show is refused.

A refused release leaves its pull request open. A refusal at the first check writes no status. A refusal or unreadable GitHub answer after you approve, or before a retried merge, posts `codeo/gate` `error` with `not merged: <reason>` when the effective mode is `local`; a moved head or base exits 3 (resetting `codeo/gate` to `pending` on a retried merge in `local` mode). When the mode is `github` or cannot be read, release writes no `codeo/gate` status. `--dry-run` and `--prepare-only` skip the guard.

Under a solo review rule with required CI checks, the first `codeo release` of a version refuses at the first check, because CI has only just started on the pull request it opens. Re-run the same command once CI has finished.

Limits:

- A release pull request that is already `APPROVED`, or needs no review (an empty `reviewDecision`), is merged by REST without these checks.
- Classic branch protection contributes its required checks (with their pinned apps) and is refused before any suite runs when it requires a review with administrators included (`enforce_admins`). Its other rules (required signatures, for example) are not inspected: an admin merge skips them when `enforce_admins` is off, and GitHub enforces them at merge when `enforce_admins` is on.
- The gate that runs is the installed codeo, not the pull request's copy.

## Running it

| Command | What it does |
|---|---|
| `codeo gate run <PR#> [--allow-pr-dockerfile]` | Validates one pull request and merges it. Container suites build `.devcontainer/Dockerfile` strictly from the trusted base branch (`$main_wt`) by default; pass `--allow-pr-dockerfile` explicitly when validating a reviewed PR that legitimately updates `.devcontainer/Dockerfile`. |
| `codeo gate run <PR#> --dry-run` | The same checks, and no GitHub write at all, no commit status included, whatever the outcome. The agy review still runs if it is configured. |
| `codeo gate run <PR#> --no-merge` | The same as a merging run, except that it never calls `gh pr merge` and never posts `success`: the `codeo/gate` status ends `pending`, and the proof comment says "validated, not merged". |
| `codeo gate next` | Takes the oldest pull request carrying the queue label that the gate would accept and runs it. A queued pull request it would refuse (a draft, a fork, an author without write access) is skipped, with one `skipping PR #<n>: <reason>` line on stderr and no change to its label or comments. Prints that nothing is queued (or that nothing queued can be validated), and exits 0, when there is none. |
| `codeo gate watch [--interval <s>] [--once]` | Loops `next`; the interval is 60 seconds by default. `--once` runs one cycle. Before every cycle it re-reads the settings (your user file and `.codeo/config.json`), and exits 2 with the usual refusal when the effective mode is no longer `local` or a setting is invalid. So `codeo gate config unset mode` stops a running `watch` at its next cycle, within the interval and after a run in flight finishes; going back to `local` needs a new `watch`. Exits 0 on `INT` or `TERM` between cycles. |
| `codeo gate queue [<PR#>]` | Validates that the pull request is open, not a draft, targets `baseBranch`, is not from a fork, and has a writer/maintainer/admin author, then adds `gate.queueLabel` via the GitHub REST API. Idempotent if already queued; defaults to the current feature branch's open PR when `<PR#>` is omitted. Needs only `gh` and `jq` (no `flock`, `setsid` or `local` mode). |
| `codeo gate unqueue [<PR#>]` | Removes `gate.queueLabel` from the pull request via the GitHub REST API (works on any PR state, including drafts or stuck PRs). Idempotent if not queued; defaults to the current feature branch's PR when `<PR#>` is omitted. Needs only `gh` and `jq`. |
| `codeo gate status` | Prints the effective settings with a source beside each value, the lock state (`unknown` if `gate.lock` exists without `flock`) and the queue. Needs only `gh`, `git` and `jq` (no `flock`, `setsid`, `tar` or `local` mode). |
| `codeo gate settings [--sources]` | Prints the effective settings, one `key=value` per line; `--sources` adds where each came from. |
| `codeo gate config set\|unset\|get\|show` | Your own settings for this repository (see [Switching modes, per user](#switching-modes-per-user)). |

Every line it prints starts `codeo gate: `.

When using one `~/.local/bin/codeo` across multiple registered projects (`codeo project add`), run `codeo gate --project <codename> <subcommand>` from any directory to operate against that project's recorded checkout, config, lock, and queue without colliding with other projects.

### Exit codes

| Code | Meaning | On the pull request |
|---|---|---|
| 0 | Merged; queued or unqueued; a green `--dry-run` or `--no-merge`; or nothing queued | Merged, then one proof comment (or label added/removed for `queue`/`unqueue`) |
| 1 | A gate failed, or the trial merge conflicted | The queue label is removed and one failure comment is posted |
| 2 | Usage, an invalid setting, no usable `.codeo/config.json` (or not a git repository), a missing prerequisite, a refused pull request, a required review the gate cannot bypass, or the effective gate mode is not `local` for a merging run | The label is kept, no comment |
| 3 | The pull request head or `origin/main` moved during the run; nothing merged | The label is kept, one comment says the pull request will be re-validated (skipped when the latest gate comment is already that notice) |
| 4 | Infrastructure: no codeo plugin found (host `codeo gate`), `gh` or the network failed (including a failed collaborator-permission read or an unreadable GitHub answer during the solo bypass check), a host suite's preflight failed, `docker` is missing or unreachable for a container suite, a container suite's checkout cannot be prepared, a required Mac is unreachable, timed out, or lacks bash 4.3, a required review did not run, the `codeo/gate` `success` status could not be written (nothing is merged), the merge call itself failed (a call that failed after the pull request was merged, deleting the branch say, counts as merged: exit 0 with the proof comment), or (`next` and `watch`) a gate failed and `gh` could not take the label off | The label is kept and no comment is posted, except in the last case, where the failure comment was posted |
| 75 | Another run holds the lock | The label is kept, no comment |

A hung test run holds the lock: the Linux gates have no local time limit, and only the Mac job has one (1800 seconds, when `timeout` or `gtimeout` exists). Stop a stuck run by hand with `SIGTERM` (not `SIGKILL`: a `SIGKILL`ed gatekeeper cannot run its cleanup trap, so its `setsid` children keep running until they exit or are stopped by hand; the next run sweeps the leftover worktrees, suite checkouts, refs and `gate.run`).

A refused pull request is one that is closed, a draft, aimed at another base, from a fork, by an author without write, maintain or admin permission on the repository (including bot accounts such as `dependabot[bot]` where the collaborator API returns HTTP 404, which `next` skips cleanly without stalling the queue), unapproved (`reviewDecision != "APPROVED"`) when `gate.requireApproval` is active, or carrying a `gate.queueLabel` whose most recent `labeled` event in GitHub issue events was not applied by a `write`/`maintain`/`admin` user (rejecting `triage`-applied labels). When the collaborator permission read (5xx/rate-limit/transport), issue events read, or a GitHub read in the solo bypass check itself fails, the gate fails closed as infrastructure (exit 4) so `next` stops rather than skipping the oldest pull request. A merging run also refuses a pull request whose required review it cannot bypass (see [A solo repository that requires a review](#a-solo-repository-that-requires-a-review)).

## The codeo/gate status and ruleset

Every run except `--dry-run` reports a commit status with the context `codeo/gate` on the pull request's head commit. The ruleset `.github/rulesets/codeo-gate.json` requires that context on the default branch, has no bypass actor, and does not require the branch to be up to date.

```mermaid
stateDiagram-v2
    [*] --> pending: run starts
    pending --> failure: a gate or the trial merge fails
    pending --> pending: head or main moved, or --no-merge
    pending --> error: infrastructure failure (exit 4) or review refusal
    pending --> success: all gates and the re-check pass
    success --> merged: gh pr merge
    success --> error: merge fails or the run is stopped
    success --> pending: head moved at the merge
```

| State | Description | Written when |
|---|---|---|
| `pending` | `validating` | A run accepts the pull request. A refused one (exit 2) gets no status, and neither does a busy lock (exit 75). |
| `pending` | `running <phase>` (for example `running tests + mac (<host>)`, `waiting on mac (<host>)`, `running agy review`) | Updated on each major phase transition (never per test file, capped at 140 characters, warning-only on failure, never after `success`, skipped on `--dry-run`). |
| `pending` | `re-validation pending` | The head or `origin/main` moved (exit 3). |
| `pending` | `validated with --no-merge; not merged` | A `--no-merge` run passed. |
| `failure` | `gate <name> failed` | A gate failed, or the trial merge conflicted (exit 1). |
| `success` | `all gates passed` | Only in a merging run, after the last re-check of the head and `origin/main`, just before `gh pr merge`. `codeo release` also posts it when the effective mode is `local`, after the engineer approves the release. |
| `error` | `run stopped before the merge; not merged`, or `not merged: <reason>` | The run ends with exit 4, or stops with a non-zero exit after `success` and before the merge. A required review that cannot be bypassed after the first status write (see [A solo repository that requires a review](#a-solo-repository-that-requires-a-review)) posts `not merged: <reason>`. A head or `origin/main` that moves at the merge (exit 3) posts `pending` instead. `codeo release` posts `not merged: <reason>` when it refuses a merge the engineer approved and the effective mode is `local`. |

### Live progress and `codeo gate status`

- **Test progress (`CODEO_TEST_PROGRESS=1`):** `codeo gate` runs `tests/run.sh` (and `tests/mac-check.sh`) with `CODEO_TEST_PROGRESS=1`, which prints `[done/total] <name> ok|FAIL (<secs>s)` as each test file finishes while keeping test files hermetic (`CODEO_TEST_PROGRESS` is unset before each test file executes). Without `CODEO_TEST_PROGRESS=1`, `tests/run.sh` output is unchanged. Older trial trees whose `tests/run.sh` ignores `CODEO_TEST_PROGRESS` still pass and show elapsed time without counts.
- **Terminal progress:** When stderr is a terminal (`CODEO_PROGRESS` not `0`), `codeo gate run`, `next`, and `watch` use the shared `lib/ui.sh` progress style: an animated cyan rotating-square spinner (`◰ ◳ ◲ ◱`, falling back to ASCII `-\|/` when `TERM=dumb` or the locale is not UTF-8) with cursor hide/restore on `EXIT`/`INT`/`TERM`, live test counts, failed count, the last finished file, and the Mac's state/counts (for example `tests 42/152 (0 failed) · last: doctor-3.test.sh [mac: 6/12 on studio.lan] (1m 48s)`), followed by a `Done in <duration>` summary on completion, honoring `NO_COLOR`. A lasting notice (`!` / `✓` / `✗`) is printed immediately on the first failed Linux or Mac test file and when the Mac finishes while Linux tests are still running.
- **Non-terminal heartbeats (`CODEO_GATE_HEARTBEAT`):** When stderr is not a terminal (e.g. `systemd` / `journalctl -f`), long phases emit plain heartbeat lines (no ANSI escapes and no carriage returns) every `CODEO_GATE_HEARTBEAT` seconds (positive integer, default `30`), plus plain early-failure notices. An idle `watch` prints no heartbeats. Setting `CODEO_PROGRESS=0` suppresses all progress and heartbeat output.
- **Active phase in `codeo gate status`:** While a run holds the lock, `gate.run` is replaced atomically on every phase change and live count update (even when `CODEO_PROGRESS=0`), and `codeo gate status` reports `busy: PR #<N>, phase: <phase>, pid <pid>, since <time>`. An older `gate.run` containing only `pid`, `pr`, and `started` continues to work cleanly.

A run stopped by `TERM`, `INT` or `HUP` after `success` checks GitHub first and posts `error` unless the pull request is already `MERGED`; stopped before `success`, its status stays `pending`. `SIGKILL` or a power loss runs no cleanup, so the status stays as last written, `success` included. A failed `error`, `pending` or `failure` write (for example a network outage that fails both the merge and the `error` write) can also leave `success` on the head until a later run overwrites it.

GitHub can refuse a merge for a moment because it has not counted the status. The gate then waits 5 seconds, checks the head and `origin/main` again and retries, up to 3 times; after that the run ends with exit 4.

A status call that fails:

- A failed `success` write, or a permission/authentication refusal (HTTP 401/403/404) on the initial `pending` write, ends the run with exit 4: nothing is merged and the queue label is kept (the `pending` refusal stops before any gate runs).
- Any other failed `pending`, `failure` or `error` write (such as a transient network or 5xx error) prints one warning line and the run goes on. A failed gate still takes the label off and posts its comment.

### GitHub App pinning (`gate.appId`)

Without `gate.appId`, the `codeo-gate` ruleset accepts `codeo/gate` from any account or app that can write commit statuses on the repository, and `codeo gate` / `codeo release` post statuses using the operator's own `gh` login (reading no key). Set `gate.appId` to your GitHub App's numeric `integration_id` in `.codeo/config.json` so `codeo gate` and `codeo release` post every `codeo/gate` status with an installation access token of that App while keeping all other GitHub calls (`pr view`, `pr merge`, comments, labels, rulesets) on the operator's login.

**Creating the GitHub App and its permissions:**

1. Create a GitHub App under your user or organization settings (**Settings → Developer settings → GitHub Apps → New GitHub App**). Give it a name (for example `codeo-gate`), set any placeholder Homepage URL, uncheck **Active** under **Webhook**, and set **Where can this GitHub App be installed?** to **Only on this account**.
2. Grant only the single minimal repository permission required: **Commit statuses: Read and write**. Leave every other repository, organization, and account permission at **No access**.
3. Create the App, record its numeric **App ID** (this is the value for `gate.appId`), generate a **Private key** (`.pem`), and install the App on the repository (selecting only the repositories it gates).

**Placing the private key on the gatekeeper:**

- Place the `.pem` private key **strictly on the gatekeeper, outside the repository** (never inside the working tree, a worktree, or `.git/`, and never as a symbolic link) with owner-only permissions (`chmod 0600`):
  ```bash
  mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/codeo"
  chmod 0700 "${XDG_CONFIG_HOME:-$HOME/.config}/codeo"
  install -m 0600 /path/to/downloaded.pem "${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate-app-<appId>.pem"
  ```
- Key path resolution order:
  1. `CODEO_GATE_APP_KEY_FILE` (absolute path, one-run override),
  2. per-user `appKeyFile` in `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json` (`codeo gate config set appKeyFile /abs/path/to/key.pem`),
  3. default `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate-app-<appId>.pem`.
- Before any suite or merge runs, `codeo gate` and `codeo release` validate the key (regular non-symlink file, outside the repository, no group or other permission bits, readable, valid RSA private key for `openssl`), sign a short-lived RS256 JWT, look up the repository installation, and mint a repository-scoped `statuses: write` installation access token. Any failure (missing/unreadable key, permissions wider than `0600`, key inside the repository, invalid key, missing `openssl`, App not installed, or missing `statuses: write` permission) stops immediately with an error naming the cause and **never falls back to the operator's login** (posting nothing).
- The installation token is passed strictly per-command (`GH_TOKEN=...`) to the `codeo/gate` status POST call only (never exported) and automatically refreshed before expiry (within 5 minutes of `expires_at`, and reactively once on HTTP 401), so runs longer than 1 hour still post their final status.
- Neither the key, its path, nor a token is passed to any suite environment (stripped by `env -i`), mounted into container suites, shipped to `linuxHost` or `macHost` SSH workers, or printed in logs, comments, or status text.

**Roll-out order for turning the pin on:**

1. Create the GitHub App with **Commit statuses: Read and write**, install it on the repository, and note its numeric App ID.
2. Place the mode-`0600` private key outside the repository on the gatekeeper (and install `openssl` if absent).
3. Upgrade the gatekeeper to a codeo release that supports App status posting.
4. Set `gate.appId` in `.codeo/config.json` in a pull request and merge it while the `codeo-gate` ruleset is still unpinned; verify on a run that `codeo/gate` is posted by the App (not your user login).
5. From an up-to-date `main`, run `scripts/rulesets.sh apply` (or `tools/rulesets.sh apply`) and `check` to write `integration_id` into `codeo-gate.json`. `/codeo:doctor` verifies the pinned `integration_id` under committed `gate.mode: "local"` (and warns when unpinned).

**Recovery from a blocked merge:**

- **Key lost, rotated, or wrong permissions:** generate a new private key in the GitHub App settings, replace the file on the gatekeeper with `chmod 0600`, and re-run `codeo gate` or `codeo release`.
- **App uninstalled or `statuses: write` revoked:** reinstall the App on the repository or restore **Commit statuses: Read and write** in the App's permissions, accept any pending permission update on the installation, and re-run.
- **Locked out after pinning before a working gatekeeper key is in place:** temporarily disable the `codeo-gate` ruleset (or remove the `integration_id` pin on `codeo/gate`) in GitHub repository settings (**Settings → Rules → Rulesets → codeo-gate**), land the fix, and re-run `scripts/rulesets.sh apply` (or `tools/rulesets.sh apply`).

**Known limit with local `runner: "host"` suites:**

A local `runner: "host"` suite runs as the same OS user as the gatekeeper, so PR code in it can read the `0600` private key directly from disk and mint/post a passing `codeo/gate` status. Stripping the environment (`env -i`) does not prevent same-user file reads. `codeo gate` and `/codeo:doctor` warn whenever `gate.appId` is combined with a local `runner: "host"` suite (including under `gate.linuxMode: "optional"`, where suites can fall back locally), and do not warn when all suites use `runner: "container"` or `runner: "macos"` or when Linux suites are offloaded with `gate.linuxMode: "required"`.

**Fork pull requests.** The gate refuses a pull request from a fork, so it gets no status and cannot be merged while `codeo-gate` is active. Put its commits on a branch of this repository and open a pull request from there.

### Turning it on

`tools/rulesets.sh` is this repository's own tool, not part of the plugin. Another project sets the two rulesets, its required CI checks and `codeo/gate`, by hand. The steps below are this repository's.

1. Install on the gatekeeper a codeo release that posts the status. The gatekeeper runs its installed codeo, not the pull request's, so a ruleset applied before this blocks every merge, a release pull request included.
2. With the committed `gate.mode` `local`, run `bash tools/rulesets.sh apply` from an up-to-date `main`. The tool reads `gate.mode` from the `.codeo/config.json` of the checkout it is in.
3. Run `bash tools/rulesets.sh check`.

The tool follows the committed `gate.mode`, never a person's own setting:

| Ruleset | `local` | `github` |
|---|---|---|
| `codeo-gate` | active (pinned to `gate.appId` when set) | disabled |
| `main-checks` | disabled | active |
| `default branch: PR only, no force-push, no delete` | as the file says: preserves `required_approving_review_count` and `require_code_owner_review` | as the file says: preserves `required_approving_review_count` and `require_code_owner_review` |

`apply` writes `codeo-gate` first under `local` and last under `github`, so a partial run leaves the required check in place. It stops at the first failed write: fix the cause and run it again.

### Switching the repository between local and github

Before switching to `local`, meet step 1 of [Turning it on](#turning-it-on): a `codeo-gate` ruleset that no installed gate posts to blocks every merge. To recover from that lockout, disable the `codeo-gate` ruleset in the repository settings; the next `apply` under `local` activates it again.

1. Change `gate.mode` in `.codeo/config.json` in a pull request.
2. Merge it under the mode still in force: through the gate when the repository is `local`, through GitHub CI when it is `github`.
3. Disable the `ci` and `qc-verdict` workflows for `local`, or enable them for `github` (`gh workflow disable <name>`, `gh workflow enable <name>`).
4. From an up-to-date `main`, run `bash tools/rulesets.sh apply`, then `bash tools/rulesets.sh check`.

When switching to `local`, merges are blocked from the moment the workflows are disabled until `apply` succeeds, because `main-checks` still requires their checks. Update the gatekeeper's checkout after either switch: the gate reads `.codeo/config.json` from it. After switching to `github`, a pull request that is already open needs a new push for the workflows to run on it.

## What runs from where

A queued pull request's tests run on your hardware, so the gate limits who can queue and trigger one: only a same-repository pull request whose author has `write`, `maintain` or `admin` permission, whose `gate.queueLabel` was applied by a `write`/`maintain`/`admin` actor (verified via the GitHub issue events API, rejecting `triage` users), and whose `reviewDecision` is `APPROVED` when `gate.requireApproval` is active is accepted.

A run makes two temporary worktrees under `<git-common-dir>/codeo/gate/`: `main-<sha>`, a trusted copy of `origin/main`, and `trial-<PR>`, the trial merge. As soon as `main-<sha>` is created, `gate.sh` switches to `$main_wt/.codeo/config.json` as the sole trusted source of `gate.*`, `review.*`, `suites`, and `container.*` (never the invoking working tree or the pull request's copy), re-verifying mode and PR trust before running any PR code. `scripts/qc-verdict.sh` runs from the gatekeeper's installed codeo against the trial tree, with exact SHAs, so a pull request that rewrites it to `exit 0` still fails. Each matched suite runs against an isolated tree: container suites build `.devcontainer/Dockerfile` strictly from `$main_wt` by default (pass `--allow-pr-dockerfile` explicitly on `codeo gate run` when validating a reviewed Dockerfile change), run with `--cap-drop=ALL`, `--security-opt=no-new-privileges`, `--pids-limit=512`, and `--network=none` (when no Compose stack is configured) against a dedicated per-suite checkout (`trial-<PR>-<suite>`), and prune stale `codeo-gate-<slug>:*` images; host suites run under a strict `env -i` allowlist (stripping `GH_TOKEN`, `GITHUB_TOKEN`, `SSH_AUTH_SOCK`, cloud credentials, and all non-allowlisted host/`CODEO_*` variables while preserving `PATH`, `HOME`, `LANG`, `LC_*`, `TERM`, `TMPDIR`, `USER`, `LOGNAME`, `XDG_*`, `TZ`, `SHELL`, `NO_COLOR`, `CI`, `CODEO_TEST_JOBS`, `CODEO_TEST_TIMES`, and `CODEO_TEST_PROGRESS=1`), reset `$trial_wt` between suites, and are refused in multi-developer repositories (`gate.requireApproval` active) unless `gate.allowHostRunner: true` is explicitly set. `gate-mac.sh` and `review.sh` are the gatekeeper's own installed copies, never the pull request's. Before the review starts, the gate replaces the trial tree's `.codeo/config.json` with `$main_wt/.codeo/config.json`, in the working tree and in one extra commit on top of the trial merge (a pull request that deletes the file, or replaces it or `.codeo` with a link, gets `$main_wt`'s copy all the same), and `review.<backend>.command` must be a bare name found on `PATH` or an absolute path: a relative path with a slash is refused (exit 4, the label is kept). The trial merge commit is made as `codeo-gate <gate@codeo.invalid>`, not as you. On every graceful exit path, `INT` and `TERM` included (not `SIGKILL`, which prevents the cleanup trap from ending `setsid` children), all worktrees, suite checkouts, containers, Compose sidecars, `refs/codeo-gate/*` refs and the Mac's job and temporary files are removed (see [The Mac](#the-mac)), and a run that takes the lock first sweeps any worktrees, suite checkouts and refs a crashed one left.

A container suite's checkout is a git repository of its own, not a linked worktree, so `git` works inside the container, which sees only that directory. `HEAD` is the trial merge, detached; `origin/<base branch>` and `origin/HEAD` are the base commit the run validated against; there is no remote and there are no tags. The gate fetches it from your repository, so a suite's commits and refs never reach yours. `scripts/gate-linux.sh` builds the same shape. Both `scripts/gate.sh` and `scripts/gate-linux.sh` pass `-e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e GIT_CONFIG_VALUE_0=<mount>` on `docker run` (where `<mount>` is `/workspaces/<repo>` in `scripts/gate.sh` and `/workspaces/<repo-slug>` in `scripts/gate-linux.sh`) so `git` accepts the mounted checkout even when the container runs as `root` or under a user ID that differs from the gatekeeper's (keeping `--cap-drop=ALL`, `--security-opt=no-new-privileges`, and `--network=none` intact, and letting the gate remove the checkout afterwards). Cases that still do not work when the container and host user IDs differ: a suite or runner that clears `GIT_CONFIG_*` (for example `env -i` or `tests/run.sh`) before running `git` inside the mounted checkout drops the injected `safe.directory` entry and hits `dubious ownership`; an image whose `git` is older than 2.31 (which enforces `safe.directory` backports while ignoring `GIT_CONFIG_COUNT`) still rejects the mount; a gatekeeper with a restrictive `umask` (such as `0077`) creates a checkout that a differing container UID (including `root`, because `--cap-drop=ALL` drops `CAP_DAC_READ_SEARCH`/`CAP_DAC_OVERRIDE`) cannot read; a suite that writes files inside the mounted checkout still needs matching user IDs or a writable directory outside the mount such as `/tmp`; and an image that sets `GIT_CONFIG_COUNT` in its own environment has that value replaced by the runner's `-e` flags. A checkout that cannot be prepared stops the run with exit 4, and so does an old one the gate cannot remove (the gate never reuses it). Git LFS content is not available in it: the checkout has no LFS store and no remote to download from, so an LFS filter set in your global or system git configuration normally makes preparing it fail. Filters configured only in your repository's `.git/config` (`git lfs install --local`, git-crypt, say) do not apply in this checkout, so a suite there sees the files as committed. `bash tests/gate-container-real.sh`, on a gatekeeper, runs codeo's Linux suites this way with real Docker.

Every gate except the Mac pipeline (`mac_start`) is started with `SIGINT` and `SIGQUIT` at their default, because the job that launches it resets them, so a test that traps `INT` sees it. A gatekeeper that was itself started with `SIGINT` ignored (a background job of a non-interactive script, say) cannot undo that. Host suites receive only the strict `env -i` allowlist above (`CODEO_TEST_JOBS` and `CODEO_TEST_TIMES` survive for `tests/run.sh`, which also drops them for individual test files). Every timestamp the gate prints is UTC (`…Z`), whatever the host's time zone and whether `TZ` is set.

## The Mac

With a `gate.macHost`, the gatekeeper sends the Mac one tar stream over `ssh`: a complete `git bundle` of the trial commit and the gatekeeper's own `gate-mac.sh`. No credential is sent. On the Mac, in a directory made with `mktemp -d`, `gate-mac.sh` initialises an empty repository, fetches the bundle and checks the commit out detached, acquires an exclusive per-`<repo-slug>/<suite>` `flock` (`$cache_base/<suite>.lock`) before touching shared `cacheDirs`, and runs each matched `macos` suite's build and test under a strict `env -i` allowlist (stripping `SSH_AUTH_SOCK`, `GH_TOKEN`, `GITHUB_TOKEN`, cloud credentials, and SSH session variables while keeping `CODEO_GATE_CACHE_DIR` and safe OS/locale/path variables), with `/opt/homebrew/bin:/usr/local/bin` in front of `PATH`. For multi-developer repositories using a shared Mac worker, run the worker inside an **ephemeral macOS VM** (for example using [Tart](https://tart.run/) or Apple Virtualization framework snapshots reset between PRs) rather than a persistent developer Mac, or switch to `gate.mode: "github"` with GitHub-hosted macOS runners. Because the bundle holds the whole history, it is slow on a very large repository. The `ssh` call sets `BatchMode=yes`, `ConnectTimeout=10` and a keepalive (`ServerAliveInterval=30`, `ServerAliveCountMax=3`), so a connection that goes silent ends after about 90 seconds instead of hanging.

Only four outcomes are infrastructure, which retries the pull request (exit 4 under `required`): `ssh` exit 255 (unreachable), a remote exit 3 (no bash 4.3, no git, a bad bundle), a `timeout` exit 124 and a `timeout -k` KILL exit 137. Any other `mac-check` exit, 127 and 143 included, is a failure of the pull request; so is a `mac-check` that itself exits 3, 124, 137 or 255, which `gate-mac.sh` reports as 1 so that a pull request's script cannot pose as an outage. Under `advisory` a Mac failure or an unreachable Mac is noted and the merge proceeds. The Mac job stops when the run ends for any reason (with `SIGTERM` followed by `SIGKILL` after a short grace period if `mac-check.sh` ignores `SIGTERM`). The tar stream is preceded by its byte count and the `ssh` input stays open until the run is over, so a Mac that sees that input close knows the gatekeeper is gone (the gate was interrupted or cancelled the run after a Linux failure, or the `timeout` killed `ssh`): it ends the job's whole process group and removes its temporary directory. A connection that drops without ever closing is noticed only when the Mac's `sshd` does, by its own keepalive.

### Setting up the Mac

- Install Homebrew bash 4.3 or later (`brew install bash`) in `/opt/homebrew/bin` or `/usr/local/bin`, which `gate-mac.sh` puts first on `PATH`; the stock `/bin/bash` 3.2 is not enough. Install `git` and `jq` too: `tests/mac-check.sh` runs `jq --version`, and the suites it runs use `jq`. Install `flock` as well (`brew install flock`): `tests/mac-check.sh` runs the `codeo` command's suites, and `codeo` takes its lock with `flock`, which macOS does not ship.
- Turn on Remote Login on the Mac (System Settings, General, Sharing); without it `ssh` is refused whatever `~/.ssh/authorized_keys` holds.
- Add the gatekeeper's public key to the Mac's `~/.ssh/authorized_keys`.
- Check that `ssh -o BatchMode=yes <host> true` answers from the gatekeeper without a prompt.
- Set the host with `codeo gate config set macHost <host>` for yourself, or `gate.macHost` in `.codeo/config.json` for everyone (or `CODEO_GATE_MAC_HOST` for one run); `/codeo:doctor`'s `gate` row probes it with the same `ssh` check on the host (inside a container the row skips it).

What runs there is the matched `macos` suites (in codeo's own repository, `tests/mac-check.sh`). With `gate.macMode` `advisory`, a Mac failure or an unreachable Mac prints one line on stderr, `codeo gate: mac (advisory): <kind> (exit <rc>); not blocking`, and the merge is not stopped, so read the output and not only the exit status.

## Remote Linux worker

When your gatekeeper runs on slower hardware (or a light controller host), `gate.linuxHost` and `gate.linuxMode` offload Linux `host` and `container` suites over SSH to a faster Linux worker while keeping `gate.macHost` (`macos` suites) running in parallel:

```bash
# Target a specific fast Linux host (falls back locally if offline/booted into Windows)
codeo gate config set linuxHost eng@i9-desktop.lan
codeo gate config set linuxMode optional

# Or auto-select the least-loaded healthy Linux worker from pool.conf
codeo gate config set linuxHost pool
codeo gate config set linuxMode optional

# Override for a single run
CODEO_GATE_LINUX_HOST=eng@i9-desktop.lan codeo gate run 42 --dry-run
```

- **`gate.linuxHost`**: an SSH host alias, `user@host[:port]`, or `pool` (which invokes `codeo-pool.sh pick --linux-worker --format target --all` to list all healthy non-local Linux workers from `pool.conf` in priority/load order, breaking equal-priority, equal-load-score ties via a persisted round-robin cursor `pool-pick.cursor` in the serve home, and falling back to single-target pick on older scripts). When `pool` returns multiple healthy Linux workers and a worker exits with an infrastructure error (`exit 3`, `124`, `137`, or `255`), `codeo gate` prints the skipped worker's error reason and `linux.log` tail and automatically tries each remaining healthy Linux worker in order (at most once per worker) while keeping any parallel `gate.macHost` run uninterrupted. Values starting with `-` are refused.
- **`gate.linuxMode`**:
  - `off` (default when `linuxHost` is unset): run Linux suites locally on the gatekeeper.
  - `optional` (default when `linuxHost` is set): attempt to offload Linux suites to the remote Linux worker(s); if `pool` finds no healthy Linux worker or every candidate fails with SSH/worker infrastructure errors (`exit 255`, `3`, `124`, `137`), print a clear diagnostic notice (including the worker's error reason and `linux.log` tail) on stderr and fall back seamlessly to local execution on the gatekeeper. A real PR test failure on the remote worker (`exit 1`) fails the PR immediately without retrying other pool workers or re-running locally.
  - `required`: require a remote Linux worker; missing `linuxHost`, no healthy pool worker, or infrastructure failures across all candidates fail closed with exit `4` (infrastructure — queue label kept, nothing merged).
- **Live and recorded host visibility**: while tests run, `gate.run` records the active Linux host (worker label, or `local` with the controller fallback reason when `linuxMode: "optional"` fell back) and active macOS host (updating immediately on pool failover or local fallback). `codeo gate status` prints `codeo gate: active linux host: ...` and `codeo gate: active mac host: ...` whenever the lock is busy; live `codeo gate` progress lines keep `on <host>` (or `on local (fallback)`) alongside `[done/total]` Linux test counts; and the PR proof comment records the Linux and macOS execution hosts (noting controller fallback when `linuxMode: "optional"` fell back to `local`).
- **Security and isolation (`scripts/gate-linux.sh`)**: mirrors `scripts/gate-mac.sh`. The gatekeeper streams a single tar archive containing `repo.bundle` (both `refs/codeo-gate/base` and `refs/codeo-gate/trial`), `suites.tsv`, `trusted-config.json` (from `$main_wt`), and the gatekeeper's own `gate-linux.sh` over SSH (`-o BatchMode=yes -o ForwardAgent=no -o ClearAllForwardings=yes`). No GitHub credentials are sent. On the worker, `gate-linux.sh` unpacks into a fresh `mktemp -d` directory, acquires an exclusive per-`<repo-slug>/<suite>` `flock`, runs `host` suites under the same strict `env -i` allowlist and `container` suites with base-branch Dockerfiles (unless `--allow-pr-dockerfile` was passed) and hardened flags (`--cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512`), remaps PR exit codes `3, 124, 137, 255 -> 1` so a PR cannot spoof an outage, and cleans up all temporary files and containers on exit or disconnect.
- **`/codeo:doctor`**: when `gate.linuxMode != off`, the `gate` row probes `gate.linuxHost` (or `pool` selection) over SSH (`-o ForwardAgent=no -o ClearAllForwardings=yes --`) and reports whether the remote Linux worker is reachable (`fail` under `required`, warning note under `optional`).

## The agy review

`gate.prReview` set to `advisory` or `required` runs `review.sh run pr` on the trial tree, with your `review.<backend>.*` settings (`review.backend`, `agy` by default) (see [What runs from where](#what-runs-from-where)). Setting either value is your standing consent to send that tree to Google. `--dry-run` still runs the review. Under `advisory` a finding is noted and never blocks. Under `required` only a validated blocking finding fails the pull request (exit 1); any other `review.sh` failure is infrastructure (exit 4, the label is kept).

## The queue

`next` reads up to 1000 pull requests carrying `gate.queueLabel` and serves them oldest first, skipping any that it would refuse (see the end of [Exit codes](#exit-codes)): a refused pull request keeps its label and does not delay the others, and when every queued pull request is refused `next` exits 0 like an idle cycle. A pull request stuck on exit 3 or 4 keeps its label and is retried every interval, so it delays the ones behind it (head-of-line blocking). `watch` naps for the interval after an idle cycle and after exit 2, 3, 4 or 75, but not after a merge or a gate failure that took the label off; a failure whose label `gh` could not take off counts as exit 4 for `next` (one failure comment per interval, not one every few seconds). To let the others pass, remove its label with `codeo gate unqueue <PR#>`.

## Working with `/codeo:close`

When `.codeo/config.json` sets `gate.mode` to `"local"`, `/codeo:close` adapts its waiting and send-back flow without giving up separation of powers (it never merges the pull request and never applies `gate.queueLabel` itself):

- **Phase 1 hand-off:** reports the pull request URL and tells the engineer to queue it with `gate.queueLabel` (or `codeo gate queue <PR#>`).
- **Phase 2 status & watch:** reads `scripts/github.sh pr gate-status <PR> <label>` (plain REST, web-session safe) instead of treating absent GitHub Actions check runs as missing required checks, reporting whether the PR is `queued`, `not queued`, `re-validating`, `validated`, or `gate failed`. Its background watch wakes on either `.state != "open"` or `.status == "failed"`.
- **Gate failure send-backs:** when the latest `<!-- codeo-gate -->` comment is a failure for the current PR head SHA (ignoring `<!-- codeo-gate:moved -->`, proof comments, and older failures superseded by a newer push), `/codeo:close` un-archives the dossier, records a `### Round <n> — gate failure` round with the failed gate and log tail, moves the board card back to In progress, and hands off to `/codeo:implement` → `/codeo:qc`.

## Running it under systemd

The gate ships no unit files. To poll every minute from a user timer, with the repository at `/home/you/project`:

```ini
# ~/.config/systemd/user/codeo-gate.service
[Unit]
Description=codeo gate: take the oldest queued pull request

[Service]
Type=oneshot
WorkingDirectory=/home/you/project
Environment=PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin
# Optional: point directly at a local codeo plugin checkout instead of the Claude plugin registry
# Environment=CODEO_ROOT=/home/you/codeo-home
ExecStart=/usr/bin/env codeo gate next
SuccessExitStatus=75
```

```ini
# ~/.config/systemd/user/codeo-gate.timer
[Unit]
Description=codeo gate: poll the queue

[Timer]
OnBootSec=1min
OnUnitInactiveSec=1min

[Install]
WantedBy=timers.target
```

Enable it with `systemctl --user enable --now codeo-gate.timer`. For an unattended gatekeeper that keeps polling when you are not logged in, also enable lingering once (`loginctl enable-linger "$USER"`). Exit 75, a busy lock, is treated as success; other non-zero exits show in `journalctl --user -u codeo-gate`.

## Turning off the GitHub workflows

The gate never edits or removes `.github/workflows/`. To stop using GitHub CI yourself, switch your own mode (see [Switching modes, per user](#switching-modes-per-user)); that changes nothing for anyone else. Disabling the workflows is a repository-wide decision for the repository's owner.

## First run

Dry-runs, `--no-merge`, real merging `codeo gate run`, `codeo gate watch --once`, and `codeo gate next` under a `systemd` user timer have all run on a Linux gatekeeper and a real Mac (`studio.lan`), with `macHost` read from `CODEO_GATE_MAC_HOST` and from `gate.macHost` in `.codeo/config.json`; each exited 0. For a new gatekeeper host, start with `codeo gate run <PR#> --dry-run`, then `--no-merge`, before letting `watch` or a timer merge. Run the dry-run with `TZ` unset.
