# codeo ls and a richer codeo list Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Issue:** [#499](https://github.com/kbajpai/codeo/issues/499) — Enhance codeo list with a codeo ls alias and richer developer output
**Dossier:** `.codeo/499/plan.md` (Q1-Q7 and their answers are the decisions below)

**Goal:** `codeo ls` works exactly like `codeo list`; both print an aligned table with a header and the local facts a developer otherwise gets from `docker ps`, `docker volume ls`, `docker inspect` and `docker stats`; `--verbose` / `--full` add the deeper facts. Nothing is started, stopped or fetched.

**Architecture:** one function, `cmd_list`, in the launcher template `templates/containers/.devcontainer/codeo`. It gathers read-only facts into rows of tab-separated cells, then one `list_table` helper computes column widths and prints. The default and verbose outputs are two column lists over the same rows, so a later `HOST` column (#383) is one more entry in a list. `.devcontainer/codeo` and both man pages are renders; every task that edits the template ends with the render sequence.

**Tech Stack:** bash (the launcher, written to the repository's portability rules: no `column`, no `date -d`, no `sed -i`, no associative arrays), docker and sbx as already used, the `tests/codeo-command*.test.sh` fake-program pattern.

**Spec:** none — the decisions are in the dossier's answered questions and restated here.

## Decisions (from the dossier)

| Q | Decision |
|---|---|
| Q1 | `list` stays the documented primary name; `ls` is an alias with its own overview row, `codeo ls` help page, completion entry, and appears beside `codeo list` in `codeo.1`. |
| Q2 | Default columns `ISSUE  KIND  NAME  WORKSPACE  STATE  UP/AGE  TREE  BRANCH` (BRANCH last). `--verbose` / `--full` (one flag, two spellings) insert `IMAGE  FRESH  RESOURCES  LOCK` before `BRANCH`, add `labels:` and `mounts:` detail lines under each row, and for a stopped container show the workspace volume's `codeo.branch` label as the branch. |
| Q3 | The caller's own `home` container is the first row by default; the caller's orphaned workspace volumes are listed only under `--verbose` / `--full`. |
| Q4 | A header is always printed; the old `#N  kind  state  branch` rows are retired; the empty case stays the single line `no issue containers or sandboxes`. |
| Q5 | TREE is `clean`, `dirty`, `clean +N`, `dirty +N` (N = commits on no `origin` branch), from one `docker exec` per running container using `git --no-optional-locks`; `-` for a stopped or unowned container. A sandbox's clone is read on the host, running or not. |
| Q6 | LOCK is the workspace lock `.codeo/active`: `<user>@<host> since <started>`, `-` when absent or the container is stopped. No lease, no network. |
| Q7 | Proceed beside #500 (it edits `cmd_go`; this plan edits `cmd_list` and help text). |

**My calls while drafting** (not asked; say if one is wrong):

- **UP/AGE** is docker's own `Status` text from `docker ps -a` with the `Up ` / `Exited (n) ` prefix and ` ago` suffix removed (`3 hours`, `2 days`), so no date arithmetic is needed. A sandbox has `-` (`sbx ls` gives no age).
- **IMAGE-AGE is dropped**; Q2 allowed "alongside or instead of", and an image's creation time needs timestamp arithmetic the launcher has no portable helper for. FRESH carries `match`, `mismatch` or `unverifiable` from `image-check.sh` run inside a running container, `-` otherwise.
- **WORKSPACE** prints the real volume name read from the container's `/workspaces` mount (even when it equals NAME), `bind <path>` for a bind mount, and a sandbox's clone directory.
- **Orphaned volumes** are volumes named `codeo-<slug>-<N>` or `codeo-<slug>-home` for the caller's slug with no container of that name; legacy `codeo-<N>` volumes are not searched. A failure to list volumes is reported on stderr and makes the exit status 1, like the other listing failures.
- **A detail that cannot be read** (one `docker exec` failing, a missing lock file) prints `-` in its cell and does not change the exit status; only docker or sbx failing to list does.
- **RESOURCES** is `<cpu> <mem>` (`0.30% 210MiB/4GiB`) from one `docker stats --no-stream` for all running containers, in verbose only; `-` for a stopped one.
- **Row order:** `home`, then containers by number, then unowned, then sandboxes by number, then orphaned volumes.

```mermaid
flowchart TD
    A["codeo ls / list [--verbose|--full]"] --> B["docker ps -a (name, state, status)"]
    B --> C["docker inspect, one call, all kept names<br/>(image, /workspaces volume, labels, mounts)"]
    C --> D{"running?"}
    D -- yes --> E["docker exec: branch, dirty, unpushed<br/>verbose: image-check.sh, .codeo/active"]
    D -- no --> F["TREE and BRANCH are -<br/>verbose: docker volume inspect codeo.branch"]
    A --> G["sbx ls, then git -C ~/codeo-N on the host"]
    A --> H["verbose only: docker stats --no-stream, docker volume ls"]
    E --> T["list_table: widths, header, rows"]
    F --> T
    G --> T
    H --> T
```

## Global Constraints

- **Read-only.** The new code may run `docker ps`, `docker inspect`, `docker image inspect`, `docker volume ls`, `docker volume inspect`, `docker stats --no-stream`, `sbx ls`, and `docker exec` into a **running** container the caller owns. It never runs `docker start`, `run`, `stop`, `rm`, `volume rm`, `volume create`, `pull` or `build`, never `docker exec`s a stopped, unowned or another owner's container, and never fetches. Tests assert this over the stub's call log.
- **Preserved from today:** ownership filtering (`owner_is_mine`, `owner_slug`), legacy `codeo-<N>` handling (label read, `unowned` kind, skipped when the same issue is listed under the login's name), a missing program skipped, both missing is an error, one program failing to list prints what the other shows and exits 1.
- **Portability:** the launcher states bash 4.3, but write the new code with no associative arrays, `mapfile`, `${x,,}`, `column`, `date -d`, `stat -c`, `sed -i` (the rules `tests/cmd-mode.test.sh` scans for). Parse `--format` output with bash and `cut`.
- **Template first.** Edit `templates/containers/.devcontainer/codeo` and `.../codeo.1` (placeholders stay), then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. The tests run the rendered `.devcontainer/codeo`. `SHA256SUMS` is release-time only and is not touched.
- **Tests:** a new case is a `t_*` function listed once in its file's `cases=( … )` array (`tests/codeo-command-cases.test.sh` enforces it). Tests never pipe into `grep -q` under `pipefail` (`tests/pipefail-safe.test.sh`).
- **Invariants document:** none is configured for this project, so there is nothing further to check the plan against.
- **Shared environment:** none is configured; no task carries `Needs lease:` and every task is proved in this checkout.
- **Footprint and #500:** this plan and #500 both change the three launcher files and `templates/containers.manifest`. Whichever merges second re-runs the render sequence and keeps both changes. This plan does not touch `docs/troubleshooting.md` (also in #342's, #495's and #500's footprints): that page only names the command and stays correct.
- **Documentation this change moves:** `.devcontainer/README.md` (the command table row and the `list` paragraph), `docs/quickstart.md` (the "see your containers" paragraph and its sample), `.sbx/README.md` (the command list), the in-code help and the man page (Tasks 1-5), and `changelog.d/499.md`. `docs/handoff.md`, `docs/troubleshooting.md` and `docs/dev-environment-sbx-evaluation.md` only name the command or quote history and are left alone. No diagram on any page changes.
- **Out of scope** (unchanged from intake): pool-aware multi-host listing (#383), network queries, any change to `shell`, `rm`, `open` or `done`.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo` | `cmd_list` rewritten; new helpers `list_table`, `list_probe`; `ls` dispatch, overview row, `help_text ls`, `list` help and man text |
| `templates/containers/.devcontainer/codeo.1` | the `codeo list` entry (columns, `--verbose`, `ls`), EXIT STATUS and EXAMPLES lines |
| `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest` | render and stamp output only |
| `tests/fixtures/codeo-command-lib.sh` | `list_stubs` answers the new read-only docker calls |
| `tests/codeo-command.test.sh` | the `t_list_*` cases rewritten, new cases added and listed |
| `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/completion.test.sh` | `ls` joins the command lists; `--verbose` row and `ls` page asserted |
| `.devcontainer/README.md`, `docs/quickstart.md`, `.sbx/README.md` | documentation tasks |
| `changelog.d/499.md` | new fragment |

**Stub contract (Task 1 writes it, later tasks extend it).** `list_stubs` answers from files in `$cm_dir`, and logs every call to `calls`:
`docker ps` → `docker_out`, lines `<name>⇥<state>⇥<status>`; `docker inspect --format … <names…>` (a format naming `.Mounts`) → for each trailing name, the line in `dinfo_<name>`: `<image>⇥<workspace mount>⇥<labels>⇥<mounts>`; `docker inspect … <name>` (owner label, as today) → `downer_<name>`; `docker exec <name> …` → `dprobe_<name>` (three lines: branch, `clean`/`dirty`, unpushed count) or, for an `image-check.sh` / `.codeo/active` command, `dimg_<name>` / `dlock_<name>`; `docker stats` → `dstats_out`; `docker volume ls` → `dvols_out`; `docker volume inspect … <name>` → `dvol_<name>`; `docker_fail` / `docker_err` and the sbx and git stubs as today.

---

### Task 1: The aligned table for containers and sandboxes

**Files:** `templates/containers/.devcontainer/codeo` (`cmd_list`, new `list_table`, `list_probe`); `tests/fixtures/codeo-command-lib.sh`; `tests/codeo-command.test.sh`.

- [ ] **Step 1: Write the failing tests.** Extend `list_stubs` with the contract above. Rewrite `t_list_rows`, `t_list_empty`, `t_list_docker_down`, `t_list_sbx_down`, `t_list_one_down_nothing_shown`, `t_list_reads_the_branch_of_a_running_owner_container`, `t_list_shows_only_own_and_legacy`, `t_list_shows_an_unlabelled_container_as_unowned`, `t_list_skips_another_owners_legacy_named_container_without_exec` and `t_list_prints_one_row_for_an_issue_the_caller_owns` to the new output, and add `t_list_header_and_alignment` (the header line is exactly `ISSUE  KIND  NAME  WORKSPACE  STATE  UP/AGE  TREE  BRANCH` at the column offsets of the rows below it; every column starts at the same offset on every line; no trailing spaces; header first), `t_list_kind_column` (KIND is `container`, `sandbox` or `unowned`: a legacy `codeo-<N>` with no owner label is `unowned` and a sandbox is `sandbox`, as today), `t_list_tree_state` (the four TREE forms from `dprobe_*` files; `-` for stopped and for unowned), `t_list_up_age` (`Up 3 hours` → `3 hours`, `Exited (0) 2 days ago` → `2 days`, `Up About an hour` → `About an hour`) and `t_list_workspace_column` (volume name from the mount; `bind <path>` for a bind mount; the sandbox clone path), each named in the `cases=( … )` array.
  Keep the existing assertions that nothing is started: no `docker (start|run|stop|rm)`, `docker exec` only for running owned containers, no `sbx exec`, no `curl`, no script download, plus the calls `git -C $cm_home/codeo-133 --no-optional-locks status --porcelain` and `docker exec codeo-alice-131 …` for a running container.
- [ ] **Step 2: Run them and see the failure.** `bash tests/run.sh codeo-command` fails: the `t_list_*` cases report the old unaligned `#9  container  paused  -` rows where a header and columns are expected.
- [ ] **Step 3: Implement.** In the template: `list_table <columns…>` reads tab-separated rows from stdin, computes each column's widest cell with `${#cell}`, pads all but the last column with `printf '%-*s'`, joins with two spaces, strips nothing else. `list_probe <container|dir>` prints `branch`, `clean|dirty`, `unpushed-count` in one `docker exec <name> bash -c …` (container) or the same git commands with `git -C` (sandbox), using `git --no-optional-locks status --porcelain` and `git rev-list --branches --not --remotes=origin | wc -l`. `cmd_list` takes `docker ps -a --format '{{.Names}}\t{{.State}}\t{{.Status}}'`, keeps the names the existing regex and ownership rules keep, makes one `docker inspect --format '{{.Config.Image}}\t…{{range .Mounts}}…' <kept names>` call, probes running owned containers and sandbox clones, builds rows in the order in Decisions, and prints the header and rows. KIND keeps today's values and meaning (`container`, `sandbox`, `unowned`), so a legacy container with no owner label and a sandbox stay distinguishable; the header is `ISSUE  KIND  NAME  WORKSPACE  STATE  UP/AGE  TREE  BRANCH`. An empty result still prints `no issue containers or sandboxes`. A failed `docker ps`, `docker inspect` listing or `sbx ls` keeps today's stderr text through `warn_listing` and exit status 1.
- [ ] **Step 4: Render.** `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`.
- [ ] **Step 5: Proof of done.** `bash tests/run.sh codeo-command` exits 0, with `t_list_header_and_alignment`, `t_list_kind_column`, `t_list_tree_state`, `t_list_up_age` and `t_list_workspace_column` among the cases it ran; then `bash tools/shellcheck.sh` exits 0.

### Task 2: The caller's `home` container is the first row

**Files:** `templates/containers/.devcontainer/codeo`; `tests/codeo-command.test.sh`.

- [ ] **Step 1: Failing tests.** Change `t_list_rows`' input to hold `codeo-alice-home`, `codeo-bob-home` and the legacy `codeo-home`; add `t_list_shows_own_home_first` (the row begins `home  container  codeo-alice-home`, appears before every `#N` row, its branch and TREE come from `docker exec codeo-alice-home … /workspaces/codeo-home`) and `t_list_never_shows_another_owners_home` (`codeo-bob-home` and the unowned legacy `codeo-home` are absent, with no `docker exec` into them). List both in `cases=( … )`.
- [ ] **Step 2: See them fail.** `bash tests/run.sh codeo-command` fails on the two new cases: the home row is missing.
- [ ] **Step 3: Implement.** Match `^codeo-$slug-home$` beside the numbered pattern; the issue cell is `home`, the folder the probe reads is `/workspaces/codeo-home`, and the row sorts first.
- [ ] **Step 4: Render** (as Task 1 Step 4).
- [ ] **Step 5: Proof of done.** `bash tests/run.sh codeo-command` exits 0.

### Task 3: `--verbose` and `--full`

**Files:** `templates/containers/.devcontainer/codeo` (`cmd_list`, `help_text list`, overview, `comp_*` need no code); `templates/containers/.devcontainer/codeo.1`; `tests/codeo-command.test.sh`; `tests/codeo-help.test.sh`; `tests/manpage.test.sh`; `tests/completion.test.sh`.

- [ ] **Step 1: Failing tests.** `t_list_verbose_columns` (header gains `IMAGE  FRESH  RESOURCES  LOCK` before `BRANCH`; `--full` prints byte-identical output); `t_list_verbose_details` (under each row the lines `labels: codeo.owner=… codeo.repo=… codeo.kind=…` and `mounts: /workspaces=volume:<name> …`, a mount other than the workspace one marked `(shared)`); `t_list_verbose_freshness_and_lock` (FRESH is the first word of `image-check.sh`'s line for a running container, `-` for a stopped one; LOCK is `<user>@<host> since <started>` from `.codeo/active`, `-` when absent or stopped); `t_list_verbose_resources` (one `docker stats --no-stream` call covering only running names); `t_list_verbose_stopped_branch_from_volume_label` (BRANCH is `<branch> (label)` from `docker volume inspect`, and `docker start` / `docker exec` never run for it); `t_list_verbose_changes_nothing` (call log holds none of the forbidden verbs); `t_list_rejects_unknown_option` (`codeo list --nope` and `codeo list extra` print usage, exit 2, as `expect_usage` does today). In the help and manpage tests: the `list` page has an OPTIONS row for `--verbose, --full` and `codeo.1`'s list entry names both flags. In `tests/completion.test.sh`: both flags complete for `list`.
- [ ] **Step 2: See them fail.** `bash tests/run.sh codeo-command codeo-help manpage completion` fails: `--verbose` is rejected as a usage error and the help and man page lack the flags.
- [ ] **Step 3: Implement** the flag loop (`--verbose | --full) verbose=1`, anything else `short_usage`), the extra probes under `((verbose))`, the detail lines, and the help and man text: the `list` page's SYNOPSIS `codeo list [--verbose | --full]`, an OPTIONS row `  --verbose, --full  also show …` (two spaces before the description, which completion parses), DESCRIPTION naming the columns and what is read, and the same in `codeo.1`. The `list` help states that nothing is started.
- [ ] **Step 4: Render** (Task 1 Step 4; `man-embed.sh` now has a real change to embed).
- [ ] **Step 5: Proof of done.** `bash tests/run.sh codeo-command codeo-help manpage completion man-embed` exits 0, and `bash tools/man-embed.sh --check` exits 0.

### Task 4: Orphaned workspace volumes under `--verbose`

**Files:** `templates/containers/.devcontainer/codeo`; `templates/containers/.devcontainer/codeo.1`; `tests/codeo-command.test.sh`.

- [ ] **Step 1: Failing tests.** `t_list_verbose_orphan_volumes` (`dvols_out` holds `codeo-alice-7`, `codeo-alice-home`, `codeo-gh-alice`, `codeo-bob-9`, `codeo-alice-5` where `codeo-alice-5` has a container: only `#7` and `home` appear, as `volume` rows after all others with STATE `no container`, BRANCH from the `codeo.branch` label); `t_list_default_does_not_list_volumes` (no `docker volume ls` call without the flag); `t_list_volume_listing_failure` (a failing `docker volume ls` prints `codeo: could not list docker volumes` plus its detail on stderr, still prints the other rows, exits 1).
- [ ] **Step 2: See them fail.** `bash tests/run.sh codeo-command` fails on the three new cases: no volume rows, no `could not list docker volumes`.
- [ ] **Step 3: Implement** with `docker volume ls --format '{{.Name}}'`, filtered by the caller's slug and diffed against the container names; failure goes through `warn_listing "docker volumes"`. Add one sentence to the `list` help and the man page entry.
- [ ] **Step 4: Render** (Task 1 Step 4).
- [ ] **Step 5: Proof of done.** `bash tests/run.sh codeo-command codeo-help manpage` exits 0.

### Task 5: `codeo ls` — the alias

**Files:** `templates/containers/.devcontainer/codeo` (dispatch, overview, `help_text`, `cur_cmd`); `templates/containers/.devcontainer/codeo.1`; `tests/codeo-help.test.sh`; `tests/manpage.test.sh`; `tests/completion.test.sh`; `tests/codeo-command.test.sh`.

- [ ] **Step 1: Failing tests.** In `tests/codeo-help.test.sh` and `tests/manpage.test.sh` add `ls` to `commands` and `hostcommands` and give `ls` the `CODEO_OWNER CODEO_HOME CODEO_SBX` environment expectation `list` has; `tests/completion.test.sh` expects `ls` among the completed commands and `--verbose` / `--full` for it in both shells. In `tests/codeo-command.test.sh`: `t_ls_is_list` (for the same stubs, `codeo ls`, `codeo ls --verbose` and `codeo ls --full` print byte-identical stdout and stderr and the same status as `codeo list`, including the partial-failure exit 1), `t_ls_help_forms` (`codeo ls --help`, `codeo ls -h` and `codeo help ls` print the `ls` page whose NAME line is `codeo ls - …` and whose body says it is the same as `codeo list`; `codeo ls --nope` prints the `ls` usage line), and `t_help_lists_commands` gains `ls`.
- [ ] **Step 2: See them fail.** `bash tests/run.sh codeo-command codeo-help manpage completion` fails: `codeo ls` prints the unknown-command usage and `ls` is missing from the overview.
- [ ] **Step 3: Implement.** `list | ls) cmd_list …` in `main`'s dispatch; the overview row `    ls          alias of list` (four-space indent, two spaces before the text, which `comp_commands` and `command_names` parse); `help_text ls` prints the `list` page with its `  codeo list` NAME, SYNOPSIS and EXAMPLES line starts replaced by `  codeo ls` (a bash `while read` loop, no `sed \b`), and `cur_cmd` accepts it so `short_usage` finds the SYNOPSIS; the EXIT STATUS paragraph says `codeo list` or `codeo ls`. In `codeo.1` the entry's tag becomes `\fBcodeo list\fR [\fB\-\-verbose\fR | \fB\-\-full\fR], \fBcodeo ls\fR …` (a single `.TP` tag line, so it renders in `mandoc` and `groff`), the EXIT STATUS line says `codeo list` or `codeo ls`, and EXAMPLES gains `codeo ls`.
- [ ] **Step 4: Render** (Task 1 Step 4).
- [ ] **Step 5: Proof of done.** `bash tests/run.sh codeo-command codeo-help manpage completion man-embed template-manifest containers` exits 0, and `bash scripts/containers.sh --check` exits 0.

### Task 6: Documentation and changelog

**Files:** `.devcontainer/README.md`; `docs/quickstart.md`; `.sbx/README.md`; `changelog.d/499.md`.

- [ ] **Step 1: `.devcontainer/README.md`.** The command table row at the `codeo list` line becomes `codeo list`, `codeo ls` with the new description. The paragraph that describes the row format `#<N>  <kind>  <state>  <branch>` is rewritten to describe what the system now does: the header, the eight default columns and what each holds, the `home` row, the three TREE forms and `-` for a stopped container, `--verbose` / `--full` and what they add (image, freshness, resources, workspace lock, `labels:` and `mounts:` lines, orphaned volumes, a stopped container's branch from its volume label), that `ls` is the same command, that nothing is started and `docker exec` is used only in running containers, and the exit status `1` when docker or sbx cannot list. Include a sample table. The rule that other owners' containers are not listed stays.
- [ ] **Step 2: `docs/quickstart.md`.** The paragraph under the `codeo list` code block shows the header and a two-row sample and names `codeo ls`.
- [ ] **Step 3: `.sbx/README.md`.** The command list names `codeo ls` beside `codeo list`.
- [ ] **Step 4: `changelog.d/499.md`**, in the format of `changelog.d/496.md`: `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, then bullets for the alias, the table and `home` row, the `--verbose` / `--full` mode, and the retired row format (#499).
- [ ] **Step 5: Proof of done.** `bash tests/run.sh links quickstart readme changelog` exits 0 (links resolve, the pages' tested facts hold, the fragment parses), and `grep -n "#<N>  <kind>" .devcontainer/README.md docs/quickstart.md` prints nothing.

### Task 7: The gates the issue names

**Files:** none.

- [ ] **Step 1:** `bash tools/man-embed.sh --check`, `bash scripts/containers.sh --check` and `bash tools/shellcheck.sh` each exit 0.
- [ ] **Step 2:** `bash tests/mac-check.sh` prints `mac-check: suites ok`.
- [ ] **Step 3:** `bash tests/run.sh` (the shell suite, whole, including `codeo-command` and `script-help`) exits 0.
- [ ] **Step 4:** `git status --short` shows only the files in the File Structure table plus `docs/plans/2026-12-19-codeo-ls-richer-list-499.md`.
- [ ] **Proof of done:** the four commands above, in that order, all succeed with the output stated.

## Acceptance criteria → tasks

| Criterion | Task |
|---|---|
| `ls` and `list` identical, incl. `--help`, `help ls`, completions, `codeo.1` | 5 (and 3 for the flags) |
| aligned columns incl. name, workspace, state/uptime, tree, home; ownership, `unowned`, exit 1 preserved | 1, 2 |
| `--verbose` / `--full`: image, freshness, details, resources, lock; nothing mutated or started | 3, 4 |
| help, `man-embed --check`, `containers --check`, shellcheck, `mac-check`, `tests/run.sh` | 3, 5, 7 |
