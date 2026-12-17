# Auto-fast-forward the home checkout (#403) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Entering the home checkout (`codeo home`, `codeo shell home`, `codeo open home`, `codeo go`, `codeo done`) or running a home skill (`/codeo:init`, `/codeo:triage`, `/codeo:wiki`, `/codeo:cleanup`, `/codeo:issue`) fast-forwards a clean base branch to `origin/<baseBranch>`, never discarding anything, and refreshes the home container's plugin when the pin moved (#403).

**Architecture:** One new managed script, `.devcontainer/scripts/home-sync.sh`, owns every rule: it acts only in the `home` role, stays silent when current, prints one `home:` line otherwise and always exits 0. Two callers run it: the launcher (`codeo-container.sh` for `home`, `shell home`, `open home`, a new `sync home`; `codeo go` and `codeo done` through that subcommand, or directly in a host clone) and the home skills, through one sentence in each home overlay's `## role-guard` section. `codeo-container.sh` also forwards `CODEO_HOME_SYNC` and `CODEO_HOME_SYNC_TIMEOUT` into the container execs it runs.

**Tech Stack:** bash 3.2 / BSD-safe scripts (`codeo-container.sh`, `home-sync.sh`), bash 4.3 (`codeo`), roff (man page), Markdown with Mermaid, bash tests (`bash tests/run.sh [pattern]`).

**Spec:** none; the issue (`.codeo/403/init.md`, acceptance criteria verbatim) and the answers to Q1-Q7 in `.codeo/403/plan.md` are the design. Q1 overlays carry the skill call (no `SKILL.md` change); Q2 `/codeo:issue` and `codeo open home` are in; Q3 `origin/<baseBranch>` may move on the fetch; Q4 no `timeout`/`gtimeout` means no sync and a notice; Q5 10 s bound, `CODEO_HOME_SYNC_TIMEOUT` and `CODEO_HOME_SYNC=off`, both forwarded into container execs, no config key; Q6 a clone without the script gets one notice; Q7 `codeo home` syncs in `codeo-container.sh` before the start script, with `--no-plugins`.

## Decision record

**Context.** The home checkout goes stale because nothing pulls it; the stale copy is what runs the scripts, overlays and plugin pin every home skill uses.
**Decision.** A single script with the rules, called from the launcher and the overlays. **Options rejected:** four `SKILL.md` edits (four `skill:` leases and a plugin release for what a seed sentence does); the sync inside `role.sh --check` (a check that writes); a fallback `git pull` in the launcher (the rules in two places); `home.sync` in `config.json` (schema work for no stated need); an unbounded fetch when no `timeout` exists (an offline `go` could hang).
**Consequences.** A project that already has its overlays adds the sentence by hand (docs and changelog say so); `wiki` has no seed, so only a project that wrote its own `wiki.md` carries it. The first entry after upgrading prints the Q6 notice until the clone is pulled once.

```mermaid
flowchart TD
    E["codeo home / shell home / open home / go / done<br/>or a home skill's overlay"] --> S["home-sync.sh"]
    S --> O{"CODEO_HOME_SYNC=off,<br/>or role is not home?"}
    O -- yes --> Q1["silent, exit 0"]
    O -- "stale:? (off the base branch)" --> N1["notice: not on base"]
    O -- no --> D{"tracked changes?"}
    D -- yes --> N2["notice: uncommitted changes"]
    D -- no --> T{"timeout or gtimeout?"}
    T -- none --> N3["notice: install coreutils"]
    T -- found --> F["git fetch origin base, bounded"]
    F -- "fail or timeout" --> N4["notice: origin did not answer"]
    F -- ok --> C{"HEAD vs origin/base"}
    C -- "same" --> Q2["silent"]
    C -- "ahead" --> N5["notice: ahead by N"]
    C -- "diverged" --> N6["notice: diverged"]
    C -- "behind" --> M["merge --ff-only, print one line"]
    M --> P{"in the container, pin moved,<br/>and not --no-plugins?"}
    P -- yes --> R["plugins.sh, then restart reminder"]
```

## Global Constraints

- **Invariants:** the project configures no invariants document; nothing to check the plan against.
- **No shared environment is configured:** no task carries `Needs lease:`, and none runs on the engineer's host (`Runs on:`); the lock's host is `container`.
- **Safe by construction:** the sync never stashes, resets, rebases, merges a non-fast-forward, checks out or deletes anything. The only write is `git fetch` (moving `refs/remotes/origin/<base>`, Q3) and, when strictly behind a clean checkout, `git merge --ff-only origin/<base>`. Untracked files do not count as dirty. It acts only when `role.sh` answers `home`; issue checkouts, strays and hosted sessions are never touched. It always exits 0 (2 on a usage error).
- **Output contract.** Up to date: nothing. Fast-forward: exactly `home: fast-forwarded <base> (<old7> → <new7>)`. Every other outcome is one line `home: not synced: <reason>`, with these reasons, exactly: `uncommitted changes to tracked files` · `ahead of origin/<base> by <n> commit(s)` · `diverged from origin/<base>` · `not on <base>` · `origin did not answer within <n>s` · `could not fetch origin/<base>` · `neither timeout nor gtimeout is installed (brew install coreutils)`. After a pin-moving fast-forward in the container: `home: plugin pin moved to <ref>; plugins.sh ran, restart any open Claude session` (or `home: plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh`). The launcher's own notice for a clone without the script: `home: not synced: this clone has no .devcontainer/scripts/home-sync.sh; run git pull in it once`. Nothing goes to stdout from `codeo go` and `codeo done` beyond what they print today: the sync's lines go to stderr there.
- **Bound and switches (Q5).** `CODEO_HOME_SYNC_TIMEOUT=<seconds>`: a positive integer, default 10, anything else is 10; applies to the fetch only (`plugins.sh` keeps its own bounds). `CODEO_HOME_SYNC=off` (exactly `off`) skips the sync silently. `codeo-container.sh` forwards each of the two, only when set, as `-e NAME=VALUE` into the execs it runs for `home`, `shell`, `open`, `exec`, `sync` and the start script, so a host override reaches the shell the engineer then starts `claude` in.
- **Bash 3.2 and BSD** in `home-sync.sh` and `codeo-container.sh`: no `${v,,}`, no associative arrays, no `mapfile`, an empty array expands as `${a[@]+"${a[@]}"}`, `timeout` → `gtimeout` as `upd_git` does. No test statement ends in `grep -q` after a pipe (`tests/pipefail-safe.test.sh`); a test that checks no process was left uses `tests/fixtures/sleep-ledger.sh`; a test that runs real `git` sets `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_NOSYSTEM` and `XDG_CONFIG_HOME` (CONTRIBUTING).
- **Managed files.** `.devcontainer/scripts/home-sync.sh` is edited in place and carries `# codeo-template: 1` on its second line. `codeo`, `codeo-container.sh` and `codeo.1` are edited in `templates/containers/.devcontainer/` only. After each launcher task run `bash scripts/containers.sh --force` so this repository's own copies are rendered (the tests read them). The revision stamps are taken once, in the last task: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, then `--force`.
- **Out of scope** (issue): issue checkouts, rebuilding the image on a Dockerfile change, `codeo update` (#406). `devcontainer-start.sh` does not change.
- **Order of tasks:** script, then launcher, then `go`/`done`, then overlays, then pages, then the stamp and the whole suite; every task ends green on its own test files.
- **Documentation moved:** `docs/home-checkout.md` (the new section and the two `git pull` lines), `.devcontainer/README.md`, `docs/troubleshooting.md`, the `codeo` help text and `codeo.1` (and its embedded copy), and `changelog.d/403.md`. No wiki module is configured, so no wiki page moves.
- **Overlap.** #421, #433, #451 and #452 are at `init` with no footprint and no changed files; nothing to compare. The `skill` exclusive resource is not touched (no `skills/**` file; no test named `*-skill.test.sh` changes).
- **Proof of done.** The `shell` suite has no single-test filter, so each task's proof is `bash tests/run.sh <pattern>` (runs the files whose name contains the pattern; exit 0) plus, after a task that touches a managed file, `bash scripts/containers.sh --check` (exit 0). Task 6 ends with the whole suite.

## Review Focus

- Dirty and diverged checkouts: every ref and file byte-identical afterwards (Task 1 compares `git rev-parse HEAD`, `git status --porcelain` and the branch ref before and after).
- Offline: an unreachable origin and a hung one (a `timeout` stub exiting 124) both end in one notice, exit 0, within the bound (Task 1).
- A stock Mac with no `timeout` or `gtimeout`: a notice, no fetch (Task 1).
- A home clone older than this change, and `CODEO_HOME_SYNC=off` with it: one notice, or none when off (Task 2).
- A stopped home container and a `go`/`done` that run several `home_exec` calls: one sync per command, `go`'s stdout still its three lines (Tasks 2 and 3).
- Pin moved by a fast-forward inside the home container: `plugins.sh` runs once, and not at all for `codeo home` (`--no-plugins`) or when the pin did not move (Tasks 1 and 2).

---

### Task 1: `home-sync.sh`

**Files:**
- Create: `.devcontainer/scripts/home-sync.sh`
- Create: `tests/home-sync.test.sh`

**Interfaces:**
- Produces: `bash .devcontainer/scripts/home-sync.sh [--no-plugins] [dir]` — `dir` anywhere inside the clone (default `.`); prints the lines in *Output contract* on stdout; exit 0 always, 2 and one `home-sync: usage: …` line on an unknown argument. Reads `CODEO_HOME_SYNC`, `CODEO_HOME_SYNC_TIMEOUT`, and `CODEO_DOCKERENV` / `CODEO_CONTAINERENV` (the container markers `role.sh` reads). The base branch is `baseBranch` in `.codeo/config.json`, else `main`. The role is `bash <root>/.devcontainer/scripts/role.sh <root>`.

- [ ] **Step 1: Write the failing test** `tests/home-sync.test.sh`, in the style of `tests/sync-main.test.sh` (a bare origin and a clone named `codeo-home` built once per file, `.devcontainer/scripts/{role,container-name,home-sync}.sh` copied in, a config with `codename` `codeo`). One case function per line below; each calls the script and asserts stdout and the refs:
  - `ff_clean_behind`: origin has 2 more commits; stdout is exactly `home: fast-forwarded main (<old7> → <new7>)`, `HEAD` equals `origin/main`, exit 0.
  - `already_current_is_silent`: stdout empty, exit 0.
  - `dirty_tracked_is_skipped`: a modified tracked file; stdout `home: not synced: uncommitted changes to tracked files`; `HEAD` and the file unchanged; **no fetch ran** (origin has new commits and `origin/main` is still the old one).
  - `untracked_file_is_not_dirty`: an untracked file and a behind clone; it fast-forwards.
  - `ahead_is_skipped` (`ahead of origin/main by 1 commit(s)`), `diverged_is_skipped` (`diverged from origin/main`): `HEAD`, index and work tree identical before and after.
  - `offline_unreachable_origin`: origin URL a missing path; `home: not synced: could not fetch origin/main`, exit 0.
  - `fetch_timeout`: a `timeout` stub (`tests/fixtures/stub-timeout.sh` pattern) that exits 124 first on `PATH`, with `CODEO_HOME_SYNC_TIMEOUT=3`; `home: not synced: origin did not answer within 3s`; the stub saw the argument `3`.
  - `default_and_invalid_bound`: unset and `abc` and `0` all pass `10` to the stub.
  - `no_timeout_binary`: `PATH` built with `tests/fixtures/path-without.sh` hiding `timeout` and `gtimeout`; the `neither timeout nor gtimeout is installed (brew install coreutils)` line and no fetch.
  - `gtimeout_fallback`: only a `gtimeout` stub on `PATH`; it is used.
  - `off_switch`: `CODEO_HOME_SYNC=off`, stdout empty, no fetch, refs unchanged.
  - `off_base_branch`: clone on another branch → `home: not synced: not on main`.
  - `not_home_is_silent`: the same clone copied to a folder `codeo-12` with a lock (role `issue:12`), and to a folder `scratch` (role `stray`): stdout empty, nothing changed.
  - `pin_moved_runs_plugins_in_container`: `CODEO_DOCKERENV` names an existing file; the new commits change `plugin.ref` in `.codeo/config.json`; a stub `.devcontainer/scripts/plugins.sh` appends a line to a ledger file; stdout is the fast-forward line then `home: plugin pin moved to <ref>; plugins.sh ran, restart any open Claude session`; the ledger has one line. A `plugin.sha` change alone does the same.
  - `pin_unchanged_or_no_plugins_flag_or_host`: pin unchanged → ledger empty; `--no-plugins` with a moved pin → empty; no container marker (`CODEO_DOCKERENV` and `CODEO_CONTAINERENV` pointing at missing files) with a moved pin → empty.
  - `plugins_failure_is_one_notice`: the stub exits 1 → `home: plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh`, exit 0.
  - `usage_error`: `--bogus` → exit 2.
  - `bounded_under_load`: the hung-origin case finishes in under 20 s of wall time (bound well above the 3 s, as CONTRIBUTING asks).
- [ ] **Step 2: Run it to see it fail**

Run: `bash tests/run.sh home-sync`
Expected: FAIL, `home-sync.sh: No such file or directory` in every case.

- [ ] **Step 3: Implement `.devcontainer/scripts/home-sync.sh`** (`#!/usr/bin/env bash`, `# codeo-template: 1`, a header comment in the style of `image-check.sh` listing the arguments, variables, lines and exit codes). The whole body is one `main()` called last, with `exit` inside it, so a fast-forward that rewrites this very file mid-run is harmless. Order, each step ending the run when it decides: off switch → `git rev-parse --show-toplevel` (silent exit 0 outside a repository) → role (`home` continues, `stale:?` prints `not on <base>`, anything else silent) → `git status --porcelain --untracked-files=no` non-empty → notice, before any network call → pick `timeout` or `gtimeout` → `GIT_TERMINAL_PROMPT=0 <t> <secs> git fetch -q origin <base> </dev/null` (exit 124 is *did not answer*, any other failure *could not fetch*) → `git rev-list --left-right --count HEAD...origin/<base>` → behind only: remember the pin (`jq -r '(.plugin.ref // "") + " " + (.plugin.sha // "")' .codeo/config.json`, empty without `jq`), `git merge -q --ff-only origin/<base>`, print the line with 7-character abbreviations, then, when a container marker exists, `--no-plugins` was not given and the pin differs, run `bash .devcontainer/scripts/plugins.sh` (its own output discarded) and print the reminder or the failure line.
- [ ] **Step 4: Run it to see it pass**

Run: `bash tests/run.sh home-sync` — Expected: exit 0, `all cases passed`. Then `bash tools/shellcheck.sh .devcontainer/scripts/home-sync.sh` — exit 0 (it exits 2, and the CI job covers it, when `shellcheck` 0.11.0 is not installed).
- [ ] **Step 5: Commit** `git add .devcontainer/scripts/home-sync.sh tests/home-sync.test.sh && git commit -m "feat: add home-sync.sh, a safe fast-forward of the home checkout (#403)"`

---

### Task 2: `codeo-container.sh` — sync on entry, the `sync home` verb, forwarded variables

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh`
- Modify: `tests/cmd-mode.test.sh` (the container script's docker-stub harness; the implementer reads it for the existing stub and case list)

**Interfaces:**
- Consumes: `home-sync.sh [--no-plugins]` from Task 1.
- Produces: `codeo-container.sh sync home` (new verb, usage line and help text updated; prints the sync's lines on stderr, always exits 0 once Docker answers); functions `sync_env_args` (sets the array `sync_env` to `-e CODEO_HOME_SYNC=<v>` and `-e CODEO_HOME_SYNC_TIMEOUT=<v>` for each of the two that is set, empty otherwise) and `home_sync <name> <folder> [--no-plugins]` (runs the script in the container's clone through `docker exec`; when the clone lacks it and `CODEO_HOME_SYNC` is not `off`, prints the Q6 notice; returns 0 always).

- [ ] **Step 1: Write the failing cases** in `tests/cmd-mode.test.sh` against the docker stub (it records each `docker` call): `home_syncs_before_start_script` (the sync exec precedes the `devcontainer-start.sh` exec and carries `--no-plugins`); `shell_home_syncs_then_opens` (sync without `--no-plugins`, then the interactive `bash -l` exec); `open_home_syncs`; `sync_home_verb` (starts a stopped container, one sync exec, exit 0); `issue_does_not_sync` (`issue <N> <branch>` and `shell <N>` make no sync exec); `env_forwarded_when_set` (`CODEO_HOME_SYNC=off CODEO_HOME_SYNC_TIMEOUT=3` appear as `-e` arguments on the sync exec, the start-script exec, the `shell` exec and the `exec home` exec; with neither set no `-e CODEO_HOME_SYNC` appears); `clone_without_script_notice` (the stub's `test -f` fails → the Q6 notice on stderr, command still succeeds; silent with `CODEO_HOME_SYNC=off`); `sync_failure_is_not_fatal`.
- [ ] **Step 2: Run to see them fail**

Run: `bash tests/run.sh cmd-mode` — Expected: the eight new cases FAIL.
- [ ] **Step 3: Implement** in `templates/containers/.devcontainer/codeo-container.sh`: `sync_env_args` and `home_sync` as above (`docker exec … -w "/workspaces/$folder" "$name" bash .devcontainer/scripts/home-sync.sh [flag]`, stdout and stderr both to stderr); call `home_sync "$resolved_name" codeo-home --no-plugins` in `bring_up` between `ensure_clone` and `run_start` when the suffix is `home`; call `home_sync` (with plugins) in `cmd_shell` and `cmd_open` after `ready_container` when the suffix is `home`; add the `sync` verb to `main`, `usage` and `help_text` (`codeo-container.sh sync home`); add `"${sync_env[@]+"${sync_env[@]}"}"` to the `docker exec` in `run_start`, `cmd_shell` and `cmd_exec`. Bash 3.2 syntax only.
- [ ] **Step 4: Render and run**

Run: `bash scripts/containers.sh --force && bash tests/run.sh cmd-mode container sandbox devcontainer` — Expected: exit 0. Then `bash scripts/containers.sh --check` — exit 0; `/bin/bash -n .devcontainer/codeo-container.sh` — exit 0.
- [ ] **Step 5: Commit** `git add templates/containers/.devcontainer/codeo-container.sh .devcontainer/codeo-container.sh tests/cmd-mode.test.sh && git commit -m "feat: codeo-container.sh syncs the home checkout on entry and forwards the sync variables (#403)"`

---

### Task 3: `codeo go` and `codeo done` sync once

**Files:**
- Modify: `templates/containers/.devcontainer/codeo`
- Modify: `tests/codeo-command-go-done-serve.test.sh` (cases go in its `cases=( … )` array, as CONTRIBUTING says)

**Interfaces:**
- Consumes: `codeo-container.sh sync home` (Task 2) and `home-sync.sh` (Task 1).
- Produces: `home_sync_entry` in `codeo`: after `home_pick` succeeds, container mode runs `(cd "$(home_dir)" && bash codeo-container.sh sync home) >&2 || true`; clone mode runs `bash "$hm_clone/.devcontainer/scripts/home-sync.sh" >&2 || true` when the script exists there, else prints the Q6 notice (silent when `CODEO_HOME_SYNC` is `off`). Called once from `cmd_go` and once from `cmd_done`, before `home_root`.

- [ ] **Step 1: Write the failing cases** with the docker and `codeo-container.sh` stubs the file already builds: `go_syncs_once_in_container` (exactly one `sync home` call across the whole run, before the board step), `done_syncs_once`, `go_stdout_unchanged_with_sync_output` (the sync prints a line; stdout is still the three `container:`/`branch:`/`host:` lines, the sync line is on stderr), `go_clone_mode_runs_script`, `go_clone_without_script_notice`, `go_off_switch_runs_nothing_noisy`, `sync_failure_does_not_stop_go`.
- [ ] **Step 2: Run to see them fail** — `bash tests/run.sh codeo-command` — Expected: the seven new cases FAIL.
- [ ] **Step 3: Implement** `home_sync_entry` next to `home_exec` in the template `codeo` and call it from `cmd_go` and `cmd_done`.
- [ ] **Step 4: Render and run** — `bash scripts/containers.sh --force && bash tests/run.sh codeo-command` — Expected: exit 0; `bash scripts/containers.sh --check` exit 0; `bash tests/mac-check.sh` syntax part is covered by CI, so also run `/bin/bash -n .devcontainer/codeo-container.sh`.
- [ ] **Step 5: Commit** `git add templates/containers/.devcontainer/codeo .devcontainer/codeo tests/codeo-command-go-done-serve.test.sh && git commit -m "feat: codeo go and done sync the home checkout once (#403)"`

---

### Task 4: the five home overlays

**Files:**
- Modify: `.codeo/overlays/init.md`, `.codeo/overlays/triage.md`, `.codeo/overlays/wiki.md`, `.codeo/overlays/cleanup.md`, `.codeo/overlays/issue.md`
- Modify: `templates/containers/.codeo/overlays/init.md`, `triage.md`, `cleanup.md`, `issue.md` (the seeds; `wiki` has none)
- Create: `tests/home-sync-overlays.test.sh`

**Interfaces:**
- Consumes: `home-sync.sh` (Task 1).
- Produces: in each file's `## role-guard` section, after the existing paragraph, this text exactly: `Then, when the check exited 0, run \`bash .devcontainer/scripts/home-sync.sh\` from the project root and relay the one line it prints (it prints nothing when the checkout is current). It never stops the skill: go on whatever it printed or exited, and when the file is missing say so in one line and go on.`

- [ ] **Step 1: Write the failing test** `tests/home-sync-overlays.test.sh`: for each of the five skills, `bash scripts/overlay.sh <skill> role-guard` exits 0 and its text contains `home-sync.sh` exactly once, after the `role.sh --check <skill>` command; for each of the four seeds the same text is present and the seed's role-guard section equals the repository overlay's (the seeds are the source new projects copy); the sentence is absent from the `plan`, `implement`, `qc` and `close` overlays (those skills run in issue checkouts).
- [ ] **Step 2: Run to see it fail** — `bash tests/run.sh home-sync-overlays` — Expected: FAIL for all five.
- [ ] **Step 3: Add the sentence** to the nine files.
- [ ] **Step 4: Run** — `bash tests/run.sh home-sync-overlays overlay role-guard containers init-overlay` — Expected: exit 0; `bash scripts/containers.sh --check` exit 0.
- [ ] **Step 5: Commit** `git add .codeo/overlays templates/containers/.codeo/overlays tests/home-sync-overlays.test.sh && git commit -m "feat: home overlays run home-sync.sh after the role check (#403)"`

---

### Task 5: documentation, help text, man page and changelog

**Files:**
- Modify: `docs/home-checkout.md`, `.devcontainer/README.md`, `docs/troubleshooting.md`, `templates/containers/.devcontainer/codeo` (help text), `templates/containers/.devcontainer/codeo.1`
- Create: `changelog.d/403.md`
- Test: the existing doc guards (`env-docs`, `links`, `man-embed`, `manpage`, `codeo-help`, `changelog`)

**Interfaces:** none produced; each page states what the system now does.

- [ ] **Step 1: Write the failing check** — the two variables are read by code but named in no page: `bash tests/run.sh env-docs` — Expected: FAIL naming `CODEO_HOME_SYNC` and `CODEO_HOME_SYNC_TIMEOUT`.
- [ ] **Step 2: `docs/home-checkout.md`.** Add a section *Keeping the home checkout current* after the home-order list, with a Mermaid flowchart (the one in this plan, in words a user reads), the output table (each `home:` line and what to do about it), the two variables and their forwarding into the container, the pin-refresh and restart reminder, the skills' overlay sentence, and the upgrade note: *a project that already has its overlays adds the sentence from `templates/containers/.codeo/overlays/<skill>.md`; a clone older than this change prints one notice until `git pull` is run in it once.* Change the two `git pull` lines (the fallback's *kept current with `git pull`* and *The clone: `git pull` on the base branch*) to say codeo does this on entry and that `git pull` remains the way on a clone with no `home-sync.sh`.
- [ ] **Step 3: `.devcontainer/README.md`** (the home container section: what entry does, the two variables, `codeo-container.sh sync home`); **`docs/troubleshooting.md`** (one row per `home: not synced:` reason with its fix). **Help text and `codeo.1`**: `home`, `shell`, `open`, `go`, `done` each say the home checkout is fast-forwarded when clean; add the two variables where `CODEO_HOME_CLONE` is described (`.B CODEO_HOME_SYNC`, `.B CODEO_HOME_SYNC_TIMEOUT`).
- [ ] **Step 4: `changelog.d/403.md`**: header lines first (`Shared state: none`, `Safe to bump mid-workflow: yes — entering the home checkout may now fast-forward it`), a blank line, then the bullets (the feature, the two variables, the overlay sentence for existing projects). Follow `bash tools/changelog.sh cat` and `tests/changelog.test.sh` for the exact form.
- [ ] **Step 5: Run** — `bash tools/man-embed.sh && bash scripts/containers.sh --force && bash tests/run.sh env-docs links man-embed manpage codeo-help changelog skills-doc` — Expected: exit 0. Then `bash scripts/containers.sh --check` exit 0.
- [ ] **Step 6: Commit** `git add docs .devcontainer templates changelog.d && git commit -m "docs: document the home checkout sync (#403)"`

---

### Task 6: stamps and the whole suite

**Files:** `templates/containers.manifest` (rewritten by the tool), the managed files' `codeo-template:` stamps.

- [ ] **Step 1:** `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force` — Expected: exit 0; the manifest lists `.devcontainer/scripts/home-sync.sh` and new revisions for `codeo`, `codeo-container.sh` and `codeo.1`.
- [ ] **Step 2: Proof** — `bash scripts/containers.sh --check` exit 0; `bash tools/man-embed.sh --check` exit 0; `bash tools/shellcheck.sh` exit 0 (or the skip note); `bash tests/run.sh` exit 0 with `all cases passed`.
- [ ] **Step 3: Commit** `git add -A templates .devcontainer && git commit -m "chore: stamp the home sync revisions (#403)"`

---

## Acceptance criteria → tasks

| Criterion | Task, proof |
|---|---|
| Behind: `codeo shell home` and `codeo home` fast-forward and print one line | 1 `ff_clean_behind`; 2 `home_syncs_before_start_script`, `shell_home_syncs_then_opens` |
| Already current: no noise | 1 `already_current_is_silent` |
| Dirty, ahead, diverged: nothing modified, one notice | 1 `dirty_tracked_is_skipped`, `ahead_is_skipped`, `diverged_is_skipped` |
| Origin unreachable or hung: succeeds within the bound | 1 `offline_unreachable_origin`, `fetch_timeout`, `bounded_under_load` |
| Container: a moved `plugin.ref` or `plugin.sha` runs `plugins.sh` | 1 `pin_moved_runs_plugins_in_container`, `pin_unchanged_or_no_plugins_flag_or_host` |
| Home skills see the synced branch without a manual pull | 4 (the five overlays), 3 (`go`, `done`) |
| `containers.sh --check` and `tests/run.sh` pass with the six scenarios | 6; scenarios are Task 1's cases |

## Not in this plan

Syncing issue checkouts, image rebuilds on a Dockerfile change, `codeo update` (#406), a `home.sync` config key, and a self-healing fallback for a clone that lacks the script.
