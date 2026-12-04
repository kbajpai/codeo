# Give containers, sandboxes and volumes an owner — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Two engineers (and two repos) sharing one Docker daemon get distinct container, volume, image and `gh`/`git` identity volumes; every container and volume records its owner and repo; `shell`, `rm` and `home` refuse another owner's container before touching it; a leftover volume of another owner or repo is never reused; the cleanup fallback checks for unpushed work.

**Architecture:** One owner id, read on the host (`CODEO_OWNER`, else `id -un`), is put into every Docker name the launcher and the host CLI build and into `codeo.owner` / `codeo.repo` labels on the container and its volume. The clone folder inside the volume stays `<codename>-<N>`, so the role guard, folder rule and VS Code route are untouched. The launcher (`codeo-container.sh`) and the host CLI (`codeo`) each carry the same four small helpers, because each is downloaded on its own and cannot source a shared file; a test fails if their bodies differ. Containers made before this change have no label: they are found by their old name, treated as the caller's own, and never refused.

**Tech Stack:** bash (host scripts on bash 3.2), `tests/*.test.sh` with stub `docker` / `sbx` on `PATH`, `scripts/containers.sh --stamp` for template revisions.

**Spec:** none separate; the decisions are under *Decision*. Issue: https://github.com/kbajpai/codeo/issues/199. Dossier: `.codeo/199/plan.md` (Q1-Q6, all answered "go with the recommended option").

## Decision

**Context.** Every container on a daemon mounts the same `codeo-gh` and `codeo-git` volumes, so everyone shares one GitHub login and the first git identity wins (C1). Names carry no repo or user (C2), `codeo rm` restarts a running container before it decides whether to remove it, and `--force` skips every check. `docker run -v codeo-N:/workspaces` reuses any leftover volume, which also holds the Claude login (C3). The cleanup fallback runs `docker rm -f` with only a manual `git status` (B12).

| Question | Decision |
|---|---|
| Q1 Scope | **Acceptance criteria plus C11, C12, C13.** C11 repo identity (a `codeo.repo` label compared on reuse, and the sandbox's clone `origin` compared), C12 the `rm` restart and `--rebuild` race, C13 the sandbox `check_name` refuses. **C9, C10, C14 are filed as their own issues** (Task 9). The templates already render the repo slug and base branch from config (`@REPO_SLUG@`, `@BASE_BRANCH@`), so "remove the `kbajpai/codeo` and `base_ref=main` defaults" needs no code change beyond the comparison. |
| Q2 Name shape | **Docker names carry the owner; the clone folder does not.** Container, volume, hostname `<codename>-<owner>-<N>` / `<codename>-<owner>-home`; image `<codename>-dev:<that name>`; credential volumes `<codename>-gh-<owner>`, `<codename>-git-<owner>`; clone folder `/workspaces/<codename>-<N>` as before. The VS Code route keeps its bare name and shared volumes (its `devcontainer.json` is a seed file existing projects never receive); the README says so. |
| Q3 Owner source | **`CODEO_OWNER`, else `id -un`**, used raw in the label and lowercased/sanitised in names (`[a-z0-9-]`, at most 24 characters). The label holds the raw value, so two owners whose sanitised names collide (`Bob.Smith`, `bob-smith`) are told apart and the second is refused. `CODEO_OWNER=<other>` is also how a caller acts on another owner's container; `--force` never lifts an ownership refusal. |
| Q4 Existing objects | **Legacy containers (`<codename>-<N>`, no label) are the caller's own, with a note.** A name is resolved new-first, then legacy; a legacy container stays addressable by `shell`, `rm`, `list`, and `--rebuild` re-creates it under its own name with labels. **Volumes are created explicitly with labels** (`docker volume create`), and an existing volume is reused only when its owner, repo and (for an issue) branch labels match; an unlabeled one is reused only when the container being rebuilt mounted it, else refused with the exact removal command. |
| Q5 Sandboxes | **Names unchanged** (an `sbx` store is per user, it has no labels); `check_name` refuses, and compares the clone's `origin` with the project repo. |
| Q6 Split | **One pull request**, tasks ordered so each is provable alone. |

**Rejected:** putting the owner in the clone folder too (rewrites `role.sh`, `folder-check.sh`, `container-name.sh` and the VS Code route for a name nobody else can see); GitHub login as the owner (needs `gh` on a host that must run with only Docker and bash, and a name that changes with `gh` being present orphans containers); copying the old shared `codeo-gh`/`codeo-git` into each user's volume (copies one person's token to everyone); refusing every unlabeled object (breaks every container built before this change).

**The record.**

| Object | Name | Labels |
|---|---|---|
| container | `<codename>-<owner>-<suffix>` (`<suffix>` is `home` or `<N>`) | `codeo.owner=<raw>`, `codeo.repo=<owner/name, lowercase>`, `codeo.kind=home\|issue` |
| `/workspaces` volume | same as the container | `codeo.owner`, `codeo.repo`, `codeo.branch=<ref>` |
| image | `<codename>-dev:<container name>` | the two existing build labels |
| `gh`, `git` volumes | `<codename>-gh-<owner>`, `<codename>-git-<owner>` | none |

**Ownership verdict** (`owner_gate <name>`, read-only `docker inspect`, run before anything starts, restarts, stops or removes the container):

| Label state | Result |
|---|---|
| no `codeo.owner` (legacy) | allowed, one `note:` line |
| owner equals the caller's raw owner and repo equals the project's | allowed |
| owner differs | refused: `<name> belongs to <x>; nothing was touched (run it as that user, or set CODEO_OWNER=<x>)` |
| repo differs | refused: `<name> belongs to repo <slug>, not <slug>; nothing was touched` |

```mermaid
sequenceDiagram
    participant U as codeo rm / shell / issue
    participant D as Docker
    U->>D: inspect labels of the resolved name (read only)
    alt another owner or another repo
        U-->>U: refuse, nothing started, restarted, stopped or removed
    else own or legacy
        U->>D: issue: build image, then rm -f, create labeled volume, run
        U->>D: rm: container_check (start, fetch, read, restart), then remove
    end
```

**Calls made under the brief (check these):**
- Two repos with the same codename and owner would share a name; the second `issue`/`home` is refused by the `codeo.repo` label. Different codenames (setup derives one from the repo name) give distinct names.
- `folder-check.sh` is not made to flag the VS Code route: it cannot tell a shared daemon from a private one. The README and `docs/troubleshooting.md` say the VS Code route shares `codeo-gh`/`codeo-git`.
- `codeo list` shows the caller's containers and legacy ones, not other owners'.
- New credential volumes start empty: each engineer runs `gh auth login` once.
- The cleanup fallback names the container as `codeo-<you>-{N}` (`codeo-{N}` for one made before owners) and runs the three reads `codeo rm` makes (`status`, `stash list`, branches not on origin after a fetch) through `docker exec` before `docker rm -f`.
- Real Docker semantics (a label on `docker volume create`, an owner-labeled `docker run`) are proved only against stubs, as everywhere in this suite; a smoke run on a host with Docker after merge is recommended, not a task.

## Global Constraints

- No invariants document, no shared environment and no `wiki` module is configured: there is no invariant check, no task carries `Needs lease:`, and `wiki:` in the footprint is `none`. The one shell suite is the proof for every task, run as `bash tests/run.sh <pattern>` (a pattern names test files by substring; there is no single-test filter).
- The launcher and the host CLI stay bash 3.2 clean (`tests/cmd-mode.test.sh`'s portability scan fails on `${x,,}`, `mapfile`, `declare -A` and GNU-only flags in `codeo-container.sh`); the sanitiser therefore uses `tr`. `codeo` already uses bash 4 features and is not scanned.
- Edit the template under `templates/containers/` (placeholders `@CODENAME@`, `@REPO_SLUG@`, `@BASE_BRANCH@`), never the rendered copy under `.devcontainer/` or `.sbx/`; after an edit run `bash scripts/containers.sh --force` to render this repository's own copy, which is what the tests run. `.devcontainer/scripts/*` are generic and edited in place. Revisions are stamped once, in Task 7 (`--stamp`, then `--force`), not per task.
- `tests/cmd-mode.test.sh` and `tests/codeo-command.test.sh` pin docker call lines literally; every task that changes a call updates those lines in the same task.
- Documentation moved: `.devcontainer/README.md` (names, volumes, `rm`, rebuild), `.devcontainer/codeo.1` and its embedded copy, `.sbx/README.md`, `docs/troubleshooting.md`. `docs/container-templates.md`, `docs/quickstart.md` and `docs/setting-up.md` state no container name this change alters and are not touched. Task 8 owns them.
- No shared environment exists, so no task is ordered around a lease. Every task runs in this checkout, in the order below.
- No `skills/**` file changes, so the `skill` exclusive resource is not touched.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-container.sh` | owner helpers, new names and labels, `owner_gate`, `ensure_volume`, rebuild order |
| `templates/containers/.devcontainer/codeo` | the same helpers, `find_container`, owner gate in `rm`, `list`, `go`, `host_kinds` |
| `templates/containers/.sbx/codeo-sandbox.sh` | `check_name` refuses and compares `origin` |
| `templates/containers/.codeo/overlays/cleanup.md`, `.codeo/overlays/cleanup.md` | fallback with the unpushed-work check |
| `templates/containers/.devcontainer/codeo.1`, `.devcontainer/codeo.1` | owner text; `tools/man-embed.sh` re-embeds it |
| `.devcontainer/codeo-container.sh`, `.devcontainer/codeo`, `.sbx/codeo-sandbox.sh`, `templates/containers.manifest` | rendered / stamped, never edited by hand |
| `tests/owner.test.sh` (new) | names, labels, volume reuse, gate, rebuild order, helper parity |
| `tests/cmd-mode.test.sh`, `tests/codeo-command.test.sh`, `tests/sandbox.test.sh`, `tests/close-removal.test.sh`, `tests/host-launch.test.sh` | updated expectations and new cases |
| `.devcontainer/README.md`, `.sbx/README.md`, `docs/troubleshooting.md`, `changelog.d/199.md` | documentation and changelog |

## Tasks

### Task 1: Owner names and labels in the launcher

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh`; Create `tests/owner.test.sh`; Modify `tests/cmd-mode.test.sh`.

**Interfaces:**
- Produces (in `codeo-container.sh`, and identical in `codeo`, Task 4):
  - `owner_raw` → prints `$CODEO_OWNER`, else `id -un`; dies `codeo-container: cannot tell who you are: set CODEO_OWNER` when empty.
  - `owner_slug <raw>` → lowercase, runs of anything but `[a-z0-9]` become one `-`, leading/trailing `-` trimmed, cut to 24 characters; dies when nothing is left.
  - `repo_id` → the lowercase `<owner>/<name>` of `$repo_url` (strip `https://github.com/` or `git@github.com:`, `.git`, trailing `/`).
  - `container_name <suffix>` → `<codename>-<slug>-<suffix>`; `legacy_name <suffix>` → `<codename>-<suffix>`.
- Produces in the launcher only: `resolve_name <suffix>` → the new name unless it is missing and the legacy name exists (then the legacy name, after `codeo-container: note: using <legacy>, made before containers had an owner`); `owner_gate <name>` (verdict table above).

- [ ] **Step 1: Write the failing tests.** New `tests/owner.test.sh`, stub `docker` as in `tests/cmd-mode.test.sh` (builtins only, calls logged, `state.<name>` file overrides `state`, `STUB_OWNER` / `STUB_REPO` answer `inspect --format '{{index .Config.Labels "codeo.owner"}}'` and `…"codeo.repo"…`). Cases, each running `codeo-container.sh` with `CODEO_OWNER` set and asserting the logged `docker run` line:
  - `names_carry_the_owner`: owner `alice`, `home` → `--name codeo-alice-home --hostname codeo-alice-home`, `-v codeo-alice-home:/workspaces -v codeo-gh-alice:/home/dev/.config/gh -v codeo-git-alice:/home/dev/.config/git`, image `codeo-dev:codeo-alice-home`, and `issue 12 feat/x` → `codeo-alice-12`; the clone and start use `/workspaces/codeo-12` (`exec codeo-alice-12 git clone … /workspaces/codeo-12`, `-w /workspaces/codeo-12`).
  - `two_users_two_names`: owners `alice`, `bob` give different container, volume and credential volume names for the same issue.
  - `owner_is_sanitised`: `CODEO_OWNER='Bob.Smith'` → `codeo-bob-smith-home` and label `codeo.owner=Bob.Smith`.
  - `labels_on_run`: the run line holds `--label codeo.owner=alice --label codeo.repo=kbajpai/codeo --label codeo.kind=home` (`issue` → `codeo.kind=issue`).
  - `no_owner_dies`: `CODEO_OWNER=` with `id` absent from `PATH` exits 1 naming `CODEO_OWNER`, no docker call but `info`.
  - `legacy_is_found`: `state.codeo-12=running`, `state` for the new name `missing`; `shell 12` execs into `codeo-12`, prints the `note:` line, and runs no `docker run`.
- [ ] **Step 2: Run it to see it fail.** `bash tests/run.sh owner` → FAIL on `names_carry_the_owner` (run line still `codeo-home`).
- [ ] **Step 3: Implement** the helpers above and thread names through `ensure_container`, `bring_up`, `cmd_home`, `cmd_issue`, `cmd_shell`: the container name and volume are `container_name`; the clone folder is a new `folder` argument (`<codename>-home` / `<codename>-<N>`) passed to `ensure_clone`, `run_start` and the shell's `-w`; `tracked`/`n` come from the suffix, not from parsing the name; `docker run` gains the three labels, and the gh/git volume names. `ensure_record` and the image tag use the resolved name. Call `owner_gate` for any container that exists before it is started, replaced or entered (`ensure_container` when `state != missing`, `cmd_shell`).
- [ ] **Step 4: Update `tests/cmd-mode.test.sh`.** Export `CODEO_OWNER=tester` in `cm_run`; the `l_*` strings and literal run lines become `codeo-tester-home` / `codeo-tester-113` with the labels and credential volumes; the call list gains two `inspect --format {{.State.Running}}` lines (new name, then legacy name) before the image lookup. Keep each case's intent.
- [ ] **Step 5: Render and prove.** `bash scripts/containers.sh --force && bash tests/run.sh owner && bash tests/run.sh cmd-mode` → both print `all cases passed`.
- [ ] **Step 6: Commit** `feat: give containers an owner and labels in the launcher (#199)`.

**Proof of done:** `bash scripts/containers.sh --force && bash tests/run.sh owner && bash tests/run.sh cmd-mode` exits 0.

### Task 2: Labeled volumes and the leftover-volume refusal

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh`; Test `tests/owner.test.sh`, `tests/cmd-mode.test.sh`.

**Interfaces:**
- Consumes: Task 1's `owner_raw`, `repo_id`, `container_name`.
- Produces: `ensure_volume <name> <branch> <replaced:0|1>` — `docker volume inspect <name>` fails → `docker volume create --label codeo.owner=<raw> --label codeo.repo=<repo_id> --label codeo.branch=<branch> <name>`. Exists with labels: owner, repo and branch must equal the caller's, the project's and `<branch>` (branch checked for issues only; `home` passes `<base_ref>` and also matches). Exists with no `codeo.owner`: allowed only when `<replaced>` is 1 (the container being rebuilt mounted it). Otherwise `die "volume <name> belongs to <owner> (repo <repo>, branch <branch>); not reused: docker volume rm <name> once nothing in it is needed"`, or for an unlabeled one `"volume <name> has no owner record and no container of yours uses it; …"`.

- [ ] **Step 1: Failing tests** in `tests/owner.test.sh` (stub answers `volume inspect` from `vol.<name>` files holding the label values, exit 1 when absent; logs `volume create`):
  - `fresh_volume_is_created_labeled`: no `vol` file → the log holds `volume create --label codeo.owner=alice --label codeo.repo=kbajpai/codeo --label codeo.branch=feat/x codeo-alice-12` immediately before `run`.
  - `foreign_volume_is_not_reused`: `vol.codeo-alice-12` labeled owner `bob` → exit 1, message names `bob`, no `run`, no `rm`.
  - `other_repo_volume_is_not_reused`, `other_branch_volume_is_not_reused`: same, exit 1 and no `run`.
  - `own_volume_is_reused`: matching labels → `run` happens, no `volume create`.
  - `unlabeled_volume_refused_unless_rebuilding_its_container`: unlabeled and the container missing → exit 1, message names `docker volume rm`; unlabeled with `--rebuild` on a container whose `/workspaces` mount is that volume → reused.
- [ ] **Step 2:** `bash tests/run.sh owner` → FAIL on `foreign_volume_is_not_reused` (the run happens).
- [ ] **Step 3: Implement** `ensure_volume` and call it in `ensure_container` right before `docker run`; for `--rebuild` capture `replaced` by comparing the existing container's `/workspaces` mount name (`docker inspect -f '{{range .Mounts}}{{if eq .Destination "/workspaces"}}{{.Name}}{{end}}{{end}}'`) with the volume name before it is removed.
- [ ] **Step 4:** update the expected call lists in `tests/cmd-mode.test.sh` (`volume inspect <name>`, `volume create …` before `run`). `bash scripts/containers.sh --force && bash tests/run.sh owner && bash tests/run.sh cmd-mode` → pass.
- [ ] **Step 5: Commit** `feat: label volumes and refuse a leftover one of another owner (#199)`.

**Proof of done:** `bash scripts/containers.sh --force && bash tests/run.sh owner && bash tests/run.sh cmd-mode` exits 0.

### Task 3: `--rebuild` removes last, and refuses another owner's container

**Files:** Modify `templates/containers/.devcontainer/codeo-container.sh`; Test `tests/owner.test.sh`, `tests/cmd-mode.test.sh`.

- [ ] **Step 1: Failing tests.**
  - `rebuild_builds_before_it_removes`: with an existing own container and `--rebuild`, the logged order is `inspect (labels)` → `build` → `rm -f <name>` → `volume inspect` → `run`; `rm -f` is not before `build`.
  - `failed_build_keeps_the_container`: stub `build` exits 1 → exit 1 and the log holds no `rm -f` and no `run`.
  - `rebuild_of_another_owners_container_is_refused`: label owner `bob` → exit 1, log holds only `info` and `inspect` calls (no `build`, `rm`, `start`, `run`).
  - `shell_of_another_owners_container_is_refused`: same for `shell 12`, no `start`.
- [ ] **Step 2:** `bash tests/run.sh owner` → FAIL on `rebuild_builds_before_it_removes` (`rm -f` first).
- [ ] **Step 3: Implement** in `ensure_container`: `owner_gate` first; for a rebuild run `choose_context`/`record_of`/`docker build` before `docker rm -f`; `docker rm -f` (and the `track mark … removed`) immediately before `ensure_volume` and `docker run`. The existing "the volumes are never touched" comment stays true and is kept.
- [ ] **Step 4:** update literal call orders in `tests/cmd-mode.test.sh`; `bash scripts/containers.sh --force && bash tests/run.sh owner && bash tests/run.sh cmd-mode` → pass.
- [ ] **Step 5: Commit** `fix: build before removing on --rebuild and refuse another owner's container (#199)`.

**Proof of done:** `bash scripts/containers.sh --force && bash tests/run.sh owner && bash tests/run.sh cmd-mode` exits 0.

### Task 4: The host CLI finds and gates containers by owner

**Files:** Modify `templates/containers/.devcontainer/codeo`; Test `tests/owner.test.sh` (helper parity), `tests/codeo-command.test.sh`.

**Interfaces:**
- Consumes: the four helpers of Task 1, pasted identically (`owner_raw`, `owner_slug`, `repo_id`, `container_name`, `legacy_name`), with `die` in place of the launcher's `codeo-container: ` prefix; `repo_id` reads the template's `@REPO_SLUG@` (the CLI has `repo_slug`).
- Produces: `find_container <N>` → prints the name of the caller's container for issue N: `container_name N` when `docker ps -a` lists it, else `legacy_name N` when listed, else `container_name N`. `owner_gate <name>` as in the launcher (message prefix `codeo:`).

- [ ] **Step 1: Failing tests.**
  - `helper_parity`, in `tests/owner.test.sh`: the function bodies of `owner_raw`, `owner_slug`, `repo_id`, `container_name`, `legacy_name` extracted with `sed -n "/^$fn() {/,/^}/p"` for each function name `$fn` from both rendered scripts are byte-identical.
  - In `tests/codeo-command.test.sh`, with the `rm_stubs` docker and `CODEO_OWNER=alice`: `rm_refuses_another_owners_container` (stub `g_inspect` returns owner `bob`): `codeo rm 5` exits 1, stderr names `bob` and `CODEO_OWNER=bob`, and the `docker` call log holds no `start`, `restart`, `stop`, `exec`, `rm`, `volume rm` or `rmi` line; `rm_refuses_even_with_force`: same with `--force`; `rm_finds_own_container`: `docker ps -a` lists `codeo-alice-5` → the removal runs on `codeo-alice-5`, its volume `codeo-alice-5` and image `codeo-dev:codeo-alice-5`; `rm_finds_legacy_container`: only `codeo-5` listed → removed under that name, with the `note:` line; `list_shows_only_own_and_legacy`: listing holds `codeo-alice-5`, `codeo-bob-6`, `codeo-7` → rows for #5 and #7 only; `go_prints_the_resolved_name`: ends `container: codeo-alice-<N>`.
- [ ] **Step 2:** `bash tests/run.sh codeo-command` → FAIL on the new cases.
- [ ] **Step 3: Implement.** `host_kinds` matches the new or legacy name; `detect_kind` messages say `codeo-<owner>-<N>`; `container_check` takes the container name instead of N (its callers pass `$name`); `cmd_rm` resolves `name=$(find_container "$n")`, runs `owner_gate` before `workspace_mount` and `container_check`, and uses `$name` for `docker rm -f`, `docker volume rm`, `docker rmi` and the `track_mark` rows; `cmd_list` matches `^<codename>-(<slug>-)?([0-9]+)$` and skips rows whose name has another slug (read the label only for a name that matches neither form); `cmd_go` prints `find_container`'s result. The sandbox paths are unchanged.
- [ ] **Step 4:** update the existing `rm_stubs` expectations (`codeo-5` → `codeo-alice-5`, extra `inspect` for the label). `bash scripts/containers.sh --force && bash tests/run.sh codeo-command && bash tests/run.sh owner` → pass.
- [ ] **Step 5: Commit** `feat: codeo rm, list and go find containers by owner and refuse another's (#199)`.

**Proof of done:** `bash scripts/containers.sh --force && bash tests/run.sh codeo-command && bash tests/run.sh owner` exits 0.

### Task 5: The sandbox check refuses

**Files:** Modify `templates/containers/.sbx/codeo-sandbox.sh`; Test `tests/sandbox.test.sh`.

**Interfaces:** `check_name <name>` keeps its signature but `die`s (exit 1, `codeo-sandbox: …`) instead of printing a `todo:`; `repo_matches <name>` → succeeds when the sandbox's clone `origin` (`sbx exec <name> git config --get remote.origin.url`) lowercases to the project's `@REPO_SLUG@`.

- [ ] **Step 1: Failing tests** in `tests/sandbox.test.sh` (existing `sb_setup`/`sb_run` stubs): `check_name_refuses_a_lock_for_another_issue` (lock `codeo-9` for sandbox `codeo-12` → exit 1, message names both, and `ensure_detached` did not run: no `sbx run -d` line); `check_name_refuses_no_lock`; `check_name_refuses_when_the_lock_cannot_be_read` (stub `exec` fails → exit 1, message `could not read the sandbox's lock`); `check_name_refuses_another_repo` (origin `https://github.com/other/thing.git` → exit 1 naming both slugs); `check_name_passes_a_matching_lock_and_repo`. Update any existing case that expected the old `todo:` lines.
- [ ] **Step 2:** `bash tests/run.sh sandbox` → FAIL on `check_name_refuses_a_lock_for_another_issue` (it exits 0 with a `todo:`).
- [ ] **Step 3: Implement.** Run `check_name` before `ensure_detached` (already so); a failed `sbx exec` is a refusal; add the `origin` comparison.
- [ ] **Step 4:** `bash scripts/containers.sh --force && bash tests/run.sh sandbox` → `all cases passed`.
- [ ] **Step 5: Commit** `fix: the sandbox name check refuses and compares the repository (#199)`.

**Proof of done:** `bash scripts/containers.sh --force && bash tests/run.sh sandbox` exits 0.

### Task 6: The cleanup fallback checks for unpushed work

**Files:** Modify `templates/containers/.codeo/overlays/cleanup.md` and `.codeo/overlays/cleanup.md`; Test `tests/close-removal.test.sh`.

- [ ] **Step 1: Failing test** `fallback_checks_unpushed_work` in `tests/close-removal.test.sh`: the `fallback:` line of both overlay files contains `docker exec`, `status --porcelain`, `stash list`, `fetch --prune origin`, `rev-list --branches --not --remotes=origin`, and each of those appears before `docker rm -f`; it names `codeo-<you>-{N}` and `codeo-{N}` as the container's names; and `name:` / `pattern:` are unchanged.
- [ ] **Step 2:** `bash tests/run.sh close-removal` → FAIL (the fallback names only `git status` in a clone).
- [ ] **Step 3: Implement** the fallback text: "the container is `codeo-<you>-{N}` (`codeo-{N}` when it was made before containers had an owner; `docker ps -a` shows which): run `docker exec NAME git -C /workspaces/codeo-{N} fetch --prune origin`, then `status --porcelain --untracked-files=normal`, `stash list` and `rev-list --branches --not --remotes=origin` the same way, and go on only when the last three print nothing; then `docker rm -f NAME`, `docker volume rm NAME`, `docker rmi codeo-dev:NAME`", keeping the existing sandbox and tracking sentences. `{name}` and `{N}` stay the only placeholders `cleanup.sh` expands.
- [ ] **Step 4:** `bash tests/run.sh close-removal && bash tests/run.sh cleanup` → pass.
- [ ] **Step 5: Commit** `fix: the cleanup fallback checks for unpushed work (#199)`.

**Proof of done:** `bash tests/run.sh close-removal && bash tests/run.sh cleanup` exits 0.

### Task 7: Man page, stamps and the manifest

**Files:** Modify `templates/containers/.devcontainer/codeo.1` and `.devcontainer/codeo.1`; `templates/containers.manifest` (written by the tool).

- [ ] **Step 1:** Edit the man page: `codeo issue` / `shell` / `rm` text says containers are named `<codename>-<owner>-<N>`, owned by `CODEO_OWNER` or the OS user, and that `rm`, `shell` and `home` refuse another owner's. Add `CODEO_OWNER` to the environment section.
- [ ] **Step 2:** `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`.
- [ ] **Step 3: Prove.** `bash scripts/containers.sh --check && bash tests/run.sh template-manifest && bash tests/run.sh man-embed && bash tests/run.sh manpage && bash tests/run.sh containers` → all pass; the manifest revisions of `codeo`, `codeo-container.sh`, `codeo.1` and `codeo-sandbox.sh` each rose by one.
- [ ] **Step 4: Commit** `chore: restamp the container templates (#199)`.

**Proof of done:** `bash scripts/containers.sh --check && bash tests/run.sh template-manifest && bash tests/run.sh man-embed && bash tests/run.sh containers` exits 0.

### Task 8: Documentation and changelog

**Files:** `.devcontainer/README.md`, `.sbx/README.md`, `docs/troubleshooting.md`, `changelog.d/199.md`.

- [ ] **Step 1: `.devcontainer/README.md`.** Update, with the diagram at the "Opening a container from the command line" section redrawn for the owner names (`docker build codeo-dev:codeo-<owner>-N`, `docker run codeo-<owner>-N`): the clone-folder/volume/Docker-name table at the top (clone folder `codeo-<N>`, Docker name and volume `codeo-<owner>-<N>`); the `codeo-gh`/`codeo-git` sentence and the Claude-login/`docker volume rm` sentence in that section; the `codeo rm` row (`docker rm -f codeo-<owner>-<N>; docker volume rm codeo-<owner>-<N>`); the "Names" table under "Using this in another project" (owner component, `<codename>-gh-<owner>`, labels); "Removing a finished container" (the ownership gate runs first, before any start or restart; the Mermaid sequence gains that step; `--force` does not lift it; `CODEO_OWNER`); "Rebuilding" (the image is built before the old container is removed, so a failed build leaves it; a volume is reused only when its labels match); a new subsection "Containers made before owners" (found by their old name, treated as yours, re-created with labels on `--rebuild`); and a paragraph that the VS Code route keeps the bare name and shared `codeo-gh`/`codeo-git` volumes, so on a shared daemon use the command-line route.
- [ ] **Step 2: `.sbx/README.md`** — `check_name` refuses, and what it compares. **`docs/troubleshooting.md`** — two entries: `belongs to <owner>` (cause, `CODEO_OWNER=<owner>` or the other user runs it) and `volume … not reused` (what the labels mean, the removal command it prints).
- [ ] **Step 3: `changelog.d/199.md`:** header lines `Shared state: none` and `Safe to bump mid-workflow: no — a container made before this change is found by its old name, but a new one under another name does not reuse its volume`, a blank line, then one bullet per behaviour in the style of the neighbouring fragments, ending `(#199)`.
- [ ] **Step 4: Prove.** `bash tests/run.sh links && bash tests/run.sh readme && bash tests/run.sh changelog && bash tests/run.sh skills-doc` → pass.
- [ ] **Step 5: Commit** `docs: document container owners (#199)`.

**Proof of done:** `bash tests/run.sh links && bash tests/run.sh readme && bash tests/run.sh changelog` exits 0.

### Task 9: File the deferred items

**Files:** none (GitHub only).

- [ ] **Step 1:** With `/codeo:issue`, file one issue each for C9 (pin and verify downloads and base images), C10 (document the role-guard overrides as trust boundaries and stop honouring them to lift a refusal) and C14 (fail-open hooks say so), each citing #194 and #199. Record the three numbers in the dossier `## Log`.

**Proof of done:** `gh issue list --search "in:body #199" --state open --limit 10` lists three new issues.

### Task 10: The whole suite

- [ ] **Step 1:** `shellcheck .devcontainer/codeo .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh tests/owner.test.sh` → no output.
- [ ] **Step 2:** `bash scripts/containers.sh --check && bash tests/run.sh` → every file prints `all cases passed`, exit 0.

**Proof of done:** `bash scripts/containers.sh --check && bash tests/run.sh` exits 0.

## Review Focus

- An owner with characters Docker rejects (`Bob.Smith`, `DOMAIN\bob`, a 40-character name, only symbols): Task 1 sanitises, cuts to 24 and refuses an empty result.
- Two owners whose sanitised names collide: Task 1 and Task 3 refuse the second by the raw `codeo.owner` label.
- A container with an owner label but no repo label, or the reverse: `owner_gate` treats a missing label as unlabeled for that field only.
- `codeo rm` against a container that is stopped and owned by another user: no `docker start` happens (Task 4).
- `--rebuild` whose build fails: the old container survives (Task 3).
- A `codeo.owner` label whose value contains spaces or `=`: compared as a whole string, never split.

## Acceptance criteria, mapped

| Criterion | Task |
|---|---|
| Two users and two repos on one host get distinct names and volumes | 1 (`two_users_two_names`), 2 |
| `rm` of another user's container is refused without restarting it | 4 (`rm_refuses_another_owners_container`, `…_even_with_force`) |
| A leftover volume of a different owner or repo is not reused | 2 (`foreign_volume_is_not_reused`, `other_repo_volume_is_not_reused`) |
| The fallback removal in cleanup checks for unpushed work | 6 |
| Tests cover each case | 1-6, 10 |
| C11, C12, C13 | 2 and 5, 3 and 4, 5 |
