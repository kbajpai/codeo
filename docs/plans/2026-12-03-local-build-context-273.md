# Build the dev container image from the local checkout by default — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo-container.sh` builds the image from the `.devcontainer` of the codeo clone the engineer is working in, falls back to the remote when there is none, lets `CODEO_CONTEXT` override both, and says which source it used. README, `--help` and the man page state the order.

**Architecture:** One function in the script, `choose_context <ref> <fresh_only>`, picks the build context in a fixed order and returns a one-line reason. `codeo` (the host command) runs the script from `~/codeo`, which has no Dockerfile beside it, so it hands the clone it was started in to the script as `CODEO_CHECKOUT`. The script never reads `~/codeo`'s own files as a context.

**Tech Stack:** bash (the script runs on bash 3.2; `codeo` needs 4.3+), the repository's `tests/*.test.sh`, `scripts/containers.sh` (template stamps and manifest), `tools/man-embed.sh`.

**Spec:** none separate; the decisions are under *Decision*. Issue: https://github.com/kbajpai/codeo/issues/273. Dossier: `.codeo/273/plan.md` (Q1-Q6).

## Decision

**Context.** A rebuild builds from `<repo_url>#main:.devcontainer` (the remote) unless `CODEO_CONTEXT` is set, so the Dockerfile an engineer reads and edits is not the one a rebuild uses.

**The order of the three sources** (first match wins):

| # | Source | When | Output says |
|---|---|---|---|
| 1 | `CODEO_CONTEXT` | set and non-empty | `CODEO_CONTEXT` |
| 2 | the local checkout's `.devcontainer` | `CODEO_REPO_URL` is not set, a `Dockerfile` is in the checkout's `.devcontainer`, and for `issue` the checkout is on the issue's branch | `the local checkout` |
| 3 | the remote, `<repo_url>#<ref>:.devcontainer` | otherwise | `the remote` plus the reason |

The local checkout is `$CODEO_CHECKOUT/.devcontainer` when `CODEO_CHECKOUT` is set (by `codeo`, or by hand), else the directory the script itself sits in. The working tree is used as it is, uncommitted edits included.

| Question | Decision (the engineer's pick) |
|---|---|
| Q1 Which clone? | The script's own directory, plus the clone `codeo` was started in when its `origin` is this repository (`owner/repo` compared, `.git` and `https://` / `git@` forms ignored). Not `CODEO_HOME_CLONE`. |
| Q2 `issue`? | Local only when the checkout's branch (`git branch --show-current`) is the issue's branch; otherwise the remote branch, and the line says why. `home` is local whatever branch the clone is on. |
| Q3 `CODEO_REPO_URL` set? | The remote, unless `CODEO_CONTEXT` is set. `codeo` then does not pass `CODEO_CHECKOUT` either. |

**Rejected:** script-directory only (`codeo home --rebuild` keeps building from the remote, so criterion 1 fails for the usual command); local for every `issue` regardless of branch (a home clone on `main` would rebuild a branch's changed Dockerfile from `main`'s).

**Calls made under the brief (check these):**
- The line is `codeo-container: building <image> from <source> (<reason>)` on stderr, printed only when a build happens. An image that exists is still reused without `--rebuild`, as today.
- `examples/csharp-angular/scripts/host-run.sh` is unchanged: its work clone stays on `main` while the issue runs on `host-run/1`, so the build still comes from the remote, as its note at line 183 says.
- `codeo-sandbox.sh` is unchanged; `codeo` passes `CODEO_CHECKOUT` only for the container kind.

```mermaid
flowchart TD
    A[build needed] --> B{CODEO_CONTEXT set?}
    B -- yes --> C[build from CODEO_CONTEXT]
    B -- no --> D{CODEO_REPO_URL set?}
    D -- yes --> R[build from the remote]
    D -- no --> E{Dockerfile in the checkout's .devcontainer?}
    E -- no --> R
    E -- yes --> F{issue and checkout not on the issue's branch?}
    F -- yes --> R
    F -- no --> L[build from the local checkout]
```

## Global Constraints

- No invariants document, no shared environment and no `wiki` module are configured, so there is no invariant check and no task needs a lease. Every task is proved in this checkout by `bash tests/run.sh <pattern>`; the suite has no single-test filter, so a pattern names the test file.
- The script stays bash 3.2 clean: `tests/cmd-mode.test.sh`'s portability scan fails on bash 4 and GNU-only constructs.
- `codeo-container.sh` and `codeo` each exist twice, the repository's own copy under `.devcontainer/` and the template under `templates/containers/.devcontainer/` with `@REPO_SLUG@`, `@BASE_BRANCH@` and `@CODENAME@` placeholders. Every edit goes into both. Each template edited gets its `codeo-template: N` raised by one, and `templates/containers.manifest` is regenerated with `bash scripts/containers.sh --stamp`. Since #264 `codeo` holds a copy of `codeo.1`: after any edit to `codeo.1` run `bash tools/man-embed.sh`.
- Other workflows in flight (#201, #262, #263) edit the manifest, the README and, for #262 and #263, `codeo`, `codeo.1` and `tests/codeo-command.test.sh`. Whoever merges second rebases and re-runs `--stamp` (Q4-Q6).
- Documentation moved: `.devcontainer/README.md` (the two `CODEO_CONTEXT` rows, a new `CODEO_CHECKOUT` row, the order), `docs/setting-up.md` and `docs/container-templates.md` (the sentence that the image is built from the Git URL), the script's header and `--help`, the man page. `docs/quickstart.md:173` stays true (a stale `CODEO_CONTEXT` is still a cause) and is not changed.
- Tasks are ordered so each is provable on its own: Task 1 the script, 2 its template, 3 `codeo`, 4 the man page and its template, 5 the docs, 6 the whole suite.

## File Structure

| File | Change |
|---|---|
| `.devcontainer/codeo-container.sh` and its template | `choose_context`, the output line, header and `--help` text |
| `.devcontainer/codeo` and its template | `local_checkout`, exported as `CODEO_CHECKOUT` by `cmd_home` and `cmd_issue` for the container kind; help text |
| `.devcontainer/codeo.1` and its template | `CODEO_CONTEXT` entry, the order |
| `templates/containers.manifest` | restamped |
| `tests/cmd-mode.test.sh` | script runs from a scratch copy; new cases |
| `tests/codeo-command.test.sh` | `CODEO_CHECKOUT` cases |
| `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md` | the order of the sources |
| `changelog.d/273.md` | release note |

### Task 1: The script chooses its build context

**Files:** `.devcontainer/codeo-container.sh`, `tests/cmd-mode.test.sh`

**Interface:** `choose_context <ref> <fresh_only:0|1> <image>` sets `build_context` and prints nothing; it prints `codeo-container: building <image> from <source> (<reason>)` to stderr. Reasons: `CODEO_CONTEXT`; `the local checkout`; `the remote: CODEO_REPO_URL is set`; `the remote: no local checkout`; `the remote branch <ref>: the local checkout is on <branch>` (`(no branch)` when empty, `git is not usable` when git is not). `ensure_container` calls it where it now sets `build_context` (line 188).

- [ ] **Step 1: Make the harness run a copy.** In `cm_run`, copy `$script` to `$cm_dir/s/codeo-container.sh` and run that, so no `Dockerfile` is beside it; add the settings `CM_CHECKOUT` (exported as `CODEO_CHECKOUT`) and make `CODEO_CHECKOUT` part of the `env -u` list. The portability scan keeps reading `$script`.
- [ ] **Step 2: Write the failing cases**, listed in `cases=( … )`:
  - `home_says_the_remote_when_there_is_no_local_checkout`: stderr holds `codeo-container: building codeo-dev:codeo-home from https://github.com/kbajpai/codeo.git#main:.devcontainer (the remote: no local checkout)`; the build call is unchanged.
  - `home_builds_from_the_dockerfile_beside_the_script` (criterion 1): create `$cm_dir/s/Dockerfile`; the build call is `build -t codeo-dev:codeo-home $cm_dir/s`; stderr says `(the local checkout)`. A second run with `--rebuild` and an edited `Dockerfile` builds from the same directory.
  - `codeo_checkout_names_the_clone`: `CM_CHECKOUT=$cm_dir/clone` with `clone/.devcontainer/Dockerfile`; the build context is `$cm_dir/clone/.devcontainer`.
  - `codeo_context_wins_over_a_local_checkout` (criterion 3): both set; the build context is `CODEO_CONTEXT`, the line says `CODEO_CONTEXT`.
  - `an_explicit_repo_url_skips_the_local_checkout`: `CM_REPO` set with a `Dockerfile` beside the script; the remote, reason `CODEO_REPO_URL is set`.
  - `issue_builds_locally_only_on_the_checkouts_branch`: a real git repo in `clone` on branch `feat/1` (`cm_with_git`); `issue 1 feat/1` builds locally; `issue 1 feat/2` builds from `…#feat/2:.devcontainer` with the reason `the local checkout is on feat/1`.
  - `no_build_line_when_the_image_exists`: `STUB_IMAGE=present`, no `building` line.
  - Update `home_builds_from_a_local_context_when_codeo_context_is_set` and every existing case that expects `$l_build`: they still hold, since the copy has no Dockerfile.
- [ ] **Step 3: Run them and see them fail.** `bash tests/run.sh cmd-mode` — expected: the new cases FAIL (no `building` line, no local build).
- [ ] **Step 4: Implement** `choose_context` in the order of the table, in bash 3.2: the directory test is `[[ -f "$dir/Dockerfile" ]]`; the script's own directory is made absolute with `cd … && pwd`; the branch comes from `git -C <checkout> branch --show-current` only when `git_is_usable`. Rewrite the header comment (lines 12-16) and the `ENVIRONMENT` section of `help_text` to list `CODEO_CONTEXT`, `CODEO_CHECKOUT` and `CODEO_REPO_URL` and state the order of the three sources in one sentence.
- [ ] **Step 5: Prove it.** `bash tests/run.sh cmd-mode` exits 0 and prints `all cases passed`. Also `bash tests/run.sh script-help` and `bash tests/run.sh host-launch`, which run the script's help and the host record.

### Task 2: The template copy and its stamp

**Files:** `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers.manifest`

- [ ] **Step 1:** Run `bash tests/run.sh containers`; it passes. Apply Task 1's script edit to the template (placeholders kept), raise `# codeo-template: 1` to `2`, run `bash scripts/containers.sh --stamp`.
- [ ] **Step 2: Prove it.** `bash tests/run.sh containers` and `bash tests/run.sh container-stamp` exit 0, and `diff .devcontainer/codeo-container.sh templates/containers/.devcontainer/codeo-container.sh` shows only the placeholder lines it showed before this task.

### Task 3: `codeo` hands the clone to the script

**Files:** `.devcontainer/codeo`, its template, `tests/codeo-command.test.sh`

**Interface:** `local_checkout` prints the absolute path of the git work tree root when: `git rev-parse --show-toplevel` succeeds in `$PWD`; its `.devcontainer/Dockerfile` exists; `git remote get-url origin` names the same `owner/repo` as `${CODEO_REPO_URL:-<default>}` (strip a trailing `.git` or `/`, keep the last two of the parts split on `/` and `:`); and `CODEO_REPO_URL` is not set. Else it prints nothing. `cmd_home` and `cmd_issue` call it before `run_script` (which changes directory) and, for `--container` only, `export CODEO_CHECKOUT=<path>` or `unset CODEO_CHECKOUT`.

- [ ] **Step 1: Write the failing cases.** Extend the stub scripts in `cm_setup` to record `checkout=${CODEO_CHECKOUT-}` in `env`; extend the `git` stub to answer `rev-parse --show-toplevel` from `$d/toplevel` and `remote get-url origin` from `$d/origin`. Cases: `home_passes_the_clone_it_was_started_in` (origin `git@github.com:kbajpai/codeo.git`, a `Dockerfile` in the clone: `checkout=` the clone); `home_passes_nothing_from_another_repository` (origin another slug); `home_passes_nothing_without_a_dockerfile`; `home_passes_nothing_when_repo_url_is_set`; `issue_passes_the_clone_for_a_container_not_a_sandbox`; `an_inherited_codeo_checkout_is_dropped` (set in the environment, not in a clone: `checkout=` empty).
- [ ] **Step 2: Run them and see them fail.** `bash tests/run.sh codeo-command` — expected: the six new cases FAIL.
- [ ] **Step 3: Implement** `local_checkout` and the two call sites in `.devcontainer/codeo` and in its template (the default URL there is the template's `@REPO_SLUG@` form); raise the template's stamp by one; run `bash scripts/containers.sh --stamp`.
- [ ] **Step 4: Prove it.** `bash tests/run.sh codeo-command` and `bash tests/run.sh containers` exit 0.

### Task 4: Help text and man page

**Files:** `.devcontainer/codeo` (its five `CODEO_CONTEXT` help lines), `.devcontainer/codeo.1`, their templates, `templates/containers.manifest`

- [ ] **Step 1:** In every `CODEO_CONTEXT` help line and in the man page entry, replace "the build context of the dev container image" with a line that says it overrides the local checkout and the remote; the `home` and `issue` help say the build uses the local checkout when there is one, else the remote. Mirror into the templates, raise the stamps, `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`.
- [ ] **Step 2: Prove it.** `bash tests/run.sh manpage`, `bash tests/run.sh man-embed`, `bash tests/run.sh codeo-help` and `bash tests/run.sh containers` exit 0.

### Task 5: Documentation

**Files:** `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md`, `changelog.d/273.md`

- [ ] **Step 1:** `.devcontainer/README.md`, *Opening a container from the command line*: rewrite the `CODEO_CONTEXT` row (line 97) so it no longer says "used only to build the image" without the order; add a `CODEO_CHECKOUT` row; add the *Which Dockerfile a build uses* paragraph with the Mermaid flowchart above and the one-line output; rewrite the row at line 178. `docs/setting-up.md:93` and `docs/container-templates.md:216`: the image is built from the clone's own `.devcontainer` when the script runs from one, else from the Git URL. `changelog.d/273.md` in the form of `changelog.d/264.md` (one bullet, `(#273)`, `Safe to bump mid-workflow: yes, with steps: run containers.sh --force`).
- [ ] **Step 2:** `tests/cmd-mode.test.sh` has `docs_readme_describes_codeo_context_as_the_devcontainer_directory` pinned to the old row text: update it to the new wording and add `docs_readme_states_the_order_of_the_three_sources`.
- [ ] **Step 3: Prove it.** `bash tests/run.sh cmd-mode`, `bash tests/run.sh links` and `bash tests/run.sh changelog` exit 0.

### Task 6: The whole suite

- [ ] **Step 1: Prove it.** `bash tests/run.sh` exits 0 with every file passing.

## Acceptance criteria, mapped

| Criterion | Task / test |
|---|---|
| Rebuilding inside a clone with an edited Dockerfile uses the edited file | 1, `home_builds_from_the_dockerfile_beside_the_script`; 3 for `codeo home --rebuild` |
| With no clone, the remote is used and the output says so | 1, `home_says_the_remote_when_there_is_no_local_checkout` |
| `CODEO_CONTEXT` wins when set | 1, `codeo_context_wins_over_a_local_checkout` |
| README and `--help` describe the order | 1 (`--help`), 4, 5 |

### Footprint

```
files:      .devcontainer/codeo-container.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, tests/cmd-mode.test.sh, tests/codeo-command.test.sh, docs/setting-up.md, docs/container-templates.md, changelog.d/273.md, docs/plans/2026-12-03-local-build-context-273.md
wiki:       none
exclusive:  none
sequenced:  beside #201 — templates/containers.manifest (Q4); beside #262 — the manifest and README (Q5); beside #263 — the manifest and README (Q6)
```
