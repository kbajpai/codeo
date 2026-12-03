# Check the tools a project declares are present in its dev container — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `.codeo/config.json` accepts a `tools` list of command names. In a dev container, `devcontainer-start.sh` prints one TODO for each listed name that `command -v` cannot find, and `/codeo:doctor` fails a `tools` row naming them all. With no list, nothing is reported. codeo's own config lists `shellcheck` and `python3`.

**Architecture:** The check is written inline in the two scripts that already read the config (a `jq` read and a `command -v` loop each); there is no new script, so existing projects get it from `devcontainer-start.sh` (a managed script, restamped) and the plugin's `doctor.sh`. It is the result-side check beside #271's input-side one: it asks whether the tool is there, however the image was built.

**Tech Stack:** bash, `jq`, `tests/*.test.sh`, `scripts/containers.sh --stamp` for the start script's template revision.

**Spec:** none separate; the decisions are under *Decision*. Issue: https://github.com/kbajpai/codeo/issues/272. Dossier: `.codeo/272/plan.md` (Q1-Q5, all answered "go with your picks").

## Decision

**Context.** `codeo-home` lacked `python3` after #252 and nothing said so. #271 will detect an image older than the Dockerfile; this check names the missing tool and also catches one a correct build failed to install.

| Question | Decision |
|---|---|
| Q1 Where is it checked? | **Only in a dev container.** The start script skips it when the sandbox marker (`${CODEO_SANDBOX_MARK:-$HOME/.codeo-sandbox}`) is present. Doctor prints no `tools` row on a host (no `/.dockerenv` and no `/run/.containerenv`) or in a sandbox. The fix named, the Dockerfile's toolchain section and a rebuild, is true only in a dev container. |
| Q2 Row when all resolve? | **`ok tools: <n> declared, all resolve`** when a list exists; no row with no list or an empty one. |
| Q3-Q5 Overlaps with #271, #201, #262 | **Proceed and coordinate** with each; see Global Constraints. |

**Rejected:** a shared managed script (`tools-check.sh`) — doctor must work in a project with no `.devcontainer/`, and the start script runs before the plugin is installed, so each would still need its own `jq` read; checking on a host and in a sandbox — the Dockerfile fix does not apply there.

**The check**, the same in both scripts:

```mermaid
flowchart TD
    A[start / doctor] --> B{in a dev container,<br/>not a sandbox?}
    B -- no --> Z[say nothing]
    B -- yes --> C{config.tools<br/>present and not empty?}
    C -- no --> Z
    C -- yes --> D{every entry a<br/>command name?}
    D -- no --> E[doctor: fail naming the entry<br/>start: skip that entry]
    D -- yes --> F{command -v finds each?}
    F -- all --> G[doctor: ok row<br/>start: nothing]
    F -- some missing --> H[doctor: one fail row naming all<br/>start: one TODO each]
```

A *command name* is a non-empty string with no whitespace and no `/`. The text a missing tool produces:

| Where | Text |
|---|---|
| start script, per tool | `<tool> is listed in .codeo/config.json's tools but is not installed in this container: add it to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools` |
| doctor `fail tools` | `not installed in this container: <a>, <b>; add each to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools in .codeo/config.json` |
| doctor `fail tools`, bad value | `tools must be a list of command names; not a command name: <entry>` (a `tools` that is not an array reads `tools must be a list of command names, found <type>`) |

**Calls made under the brief (check these):**
- The container test reuses #271's names for the test hooks, `CODEO_DOCKERENV` and `CODEO_CONTAINERENV` (paths standing in for `/.dockerenv` and `/run/.containerenv`). Whichever of #271 and this lands second keeps the first's definition.
- A list that is present but empty prints no row, as an absent one does.
- With an unusable config, doctor prints no `tools` row (like `priority-labels`); the config check already fails.
- The start script never fails on a bad entry: it skips it, and doctor is where the bad entry is reported.
- The docs say the list is a second place to update when a package is added (the issue's last requirement).

## Global Constraints

- No invariants document, no shared environment and no `wiki` module is configured: there is no invariant check, no task carries `Needs lease:`, and `wiki:` in the footprint is `none`. The one shell suite is the proof; it has no `filter`, so each task's proof is `bash tests/run.sh <pattern>`, the pattern naming the test file.
- `devcontainer-start.sh` is the template's only copy (`.devcontainer/scripts/`); its `codeo-template` stamp is raised by `bash scripts/containers.sh --stamp`, which also rewrites `templates/containers.manifest`.
- A new config key goes into `lib/config-keys.tsv` and the key list in `lib/env.sh`'s header together.
- Other workflows in flight, each answered *proceed and coordinate*: #271 (`devcontainer-start.sh`, `doctor.sh`, the manifest, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `.devcontainer/README.md`, `docs/container-templates.md`, `docs/troubleshooting.md`), #201 (the same scripts and tests, `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`, the manifest, `docs/troubleshooting.md`, `docs/container-templates.md`) and #262 (the manifest, `.devcontainer/README.md`, `docs/container-templates.md`). Every edit here is a new block or line. Whoever merges second rebases, re-runs `bash scripts/containers.sh --stamp`, and corrects the doctor entry count in `docs/troubleshooting.md`.
- Tasks are ordered so each is provable alone: the key (1), the start script (2), doctor (3), codeo's own list (4), documentation (5), the whole suite (6).
- Documentation moved: `docs/configuration.md` (the `tools` row, and doctor's list of checks), `docs/troubleshooting.md` (the `tools` check), `docs/container-templates.md` (the second place to update), `.devcontainer/README.md` (the start script's new TODO). No diagram on those pages changes. `docs/setting-up.md` and `docs/quickstart.md` state nothing this makes wrong.

## File Structure

| File | Change |
|---|---|
| `lib/config-keys.tsv`, `lib/env.sh` | the `tools` key |
| `.devcontainer/scripts/devcontainer-start.sh` | the check, one TODO per missing tool; header comment |
| `tests/devcontainer.test.sh` | start-script cases |
| `scripts/doctor.sh` | the `tools` check; header comment |
| `tests/doctor.test.sh` | doctor cases |
| `.codeo/config.json` | `"tools": ["shellcheck", "python3"]` |
| `templates/containers.manifest` | restamped |
| `docs/configuration.md`, `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md` | documentation |
| `changelog.d/272.md` | fragment, in the shape of `changelog.d/273.md` |

### Task 1: The `tools` key is known

**Files:** modify `lib/config-keys.tsv`, `lib/env.sh`, `tests/doctor.test.sh`.

- [ ] **Step 1: write the failing case** `doctor_config_keys_accepts_tools` in `tests/doctor.test.sh`: the healthy config plus `"tools":["jq"]`; `run` exits 0 and the `config-keys` line is `ok`. Add it to the case list.
- [ ] **Step 2: see it fail.** Run the proof. Expected: `FAIL`, the line reads `fail config-keys: unknown key tools`.
- [ ] **Step 3: add** `tools` and `tools.[]` to `lib/config-keys.tsv`, and `#   tools[]                 optional; command names the dev container must provide ...` to the key list in `lib/env.sh`.
- [ ] **Step 4: see it pass.**

**Proof of done:** `bash tests/run.sh doctor` exits 0 and prints `all cases passed`.

### Task 2: The start script reports each missing tool

**Files:** modify `.devcontainer/scripts/devcontainer-start.sh`, `tests/devcontainer.test.sh`.

- [ ] **Step 1: write the failing cases** next to `start_in_a_sandbox_skips_the_folder_check`, using `ds_setup` and `ds_ready_run` with a scratch config holding `tools`. Cases: `start_lists_a_todo_for_each_missing_tool_naming_it` (two absent names, `no-such-tool-a` and `no-such-tool-b`: two TODOs, each naming its tool and the Dockerfile section); `start_says_nothing_when_every_tool_resolves` (`bash` and `jq`: no tool TODO, output ends `ready`); `start_says_nothing_without_a_tools_list` (no key; and `"tools":[]`); `start_skips_the_tools_check_in_a_sandbox` (marker present, absent tool: no TODO); `start_skips_an_entry_that_is_not_a_command_name` (`""`, `"a b"`, `5`, `"x/y"` beside one absent name: exactly one TODO); `start_ignores_a_tools_value_that_is_not_a_list` (`"tools":"shellcheck"`: no TODO, exit 0). Add them to the case list.
- [ ] **Step 2: see them fail.** Run the proof. Expected: the two positive cases fail, the rest pass.
- [ ] **Step 3: implement** a step `3a-tools` after the folder check (3a') and before 3b: skipped when the sandbox marker exists; `jq -r '.tools // [] | if type == "array" then .[] | strings else empty end' .codeo/config.json`, read into a loop; an entry empty, containing whitespace or `/`, is skipped; `command -v "$tool" >/dev/null 2>&1 || add_todo "…"` with the text in the table. A `jq` failure is silent. Update the header comment's list of what the script reports.
- [ ] **Step 4: see them pass.**

**Proof of done:** `bash tests/run.sh devcontainer` exits 0 and prints `all cases passed`.

### Task 3: `/codeo:doctor` fails a missing tool

**Files:** modify `scripts/doctor.sh`, `tests/doctor.test.sh`.

- [ ] **Step 1: write the failing cases.** Each runs in the scratch project with `CODEO_DOCKERENV` pointing at an existing file (a container) unless said otherwise, and `CODEO_SANDBOX_MARK` at an absent file. `doctor_tools_fails_naming_every_missing_tool` (two absent names: one `fail tools:` line naming both and the Dockerfile fix); `doctor_tools_is_ok_when_all_resolve` (`ok tools: 2 declared, all resolve`); `doctor_tools_prints_no_row_without_a_list` (absent key, then `[]`); `doctor_tools_prints_no_row_on_a_host` (neither container file exists); `doctor_tools_prints_no_row_in_a_sandbox` (marker present); `doctor_tools_fails_a_value_that_is_not_a_list` (`"tools":"jq"`); `doctor_tools_fails_an_entry_that_is_not_a_command_name` (`[""]`, `["a b"]`, `[5]`); `doctor_tools_prints_no_row_when_the_config_is_unusable`; `doctor_tools_row_appears_in_the_markdown_table`. Add them to the case list.
- [ ] **Step 2: see them fail.**
- [ ] **Step 3: implement** after the `suites` check: the container test (`${CODEO_DOCKERENV:-/.dockerenv}` or `${CODEO_CONTAINERENV:-/run/.containerenv}` exists, and the sandbox marker does not), then `jq` reads `.tools`; map to the three outcomes in the table with `report`. Add `tools (only in a dev container, and only when the config lists tools)` to the header comment's list of checks.
- [ ] **Step 4: see them pass.**

**Proof of done:** `bash tests/run.sh doctor` exits 0 and prints `all cases passed`.

### Task 4: codeo lists its own tools, and the manifest is restamped

**Files:** modify `.codeo/config.json`, `templates/containers.manifest`.

- [ ] **Step 1: add** `"tools": ["shellcheck", "python3"]` to `.codeo/config.json` (after `suites`).
- [ ] **Step 2:** run `bash scripts/containers.sh --stamp`. Expected: `containers: stamped .devcontainer/scripts/devcontainer-start.sh 2` and the manifest's line for that file changes.
- [ ] **Step 3:** run `bash scripts/doctor.sh` in this checkout. In this container, built before #252 added `python3`, expect `fail tools: not installed in this container: python3; …`, and `config-keys` `ok`; in an up-to-date container the `tools` row is `ok`. The row's text is the observation, not a gate.

**Proof of done:** `bash tests/run.sh template-manifest` and `bash tests/run.sh containers` exit 0, `bash scripts/containers.sh --check` exits 0, and `jq -e '.tools == ["shellcheck","python3"]' .codeo/config.json` prints `true`.

### Task 5: Documentation

**Files:** modify `docs/configuration.md`, `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`; create `changelog.d/272.md`.

- [ ] **`docs/configuration.md`** — a `tools` row after `skipGlobs`: optional, default none; command names the dev container must provide; `devcontainer-start.sh` lists a TODO for each one `command -v` cannot find, `/codeo:doctor` fails it, both only in a dev container; names only, no versions. In the paragraph that lists doctor's checks, add `tools` after each suite's `build` and `test`, and note it prints only in a container.
- [ ] **`docs/troubleshooting.md`** — a `**tools.**` entry in *Checks from /codeo:doctor*, after `containers`: printed only in a dev container with a `tools` list; `not installed in this container: …` and its two fixes (add to the Project toolchain section and rebuild; or remove it from `tools`); the `tools must be a list of command names` form; the group's `(15 entries)` becomes 16 and the contents list gains the entry.
- [ ] **`docs/container-templates.md`** — in *Adding your toolchain*, a paragraph: a tool the project needs is installed in the Dockerfile and named in `tools`, two places to update when a package is added; the list holds command names, not packages; a start-up TODO and a doctor failure follow when they disagree.
- [ ] **`.devcontainer/README.md`** — where the start script's reports are listed, one line for the missing-tool TODO, and that a sandbox is skipped.
- [ ] **`changelog.d/272.md`** — in the shape of `changelog.d/273.md`: `Config schema: none` (a new optional key, nothing that reads it breaks), `Shared state: none`, `Safe to bump mid-workflow: yes, with steps: run containers.sh --force to refresh devcontainer-start.sh`, then one bullet per behaviour, each ending `(#272)`.

**Proof of done:** `bash tests/run.sh links`, `bash tests/run.sh changelog` and `bash tests/run.sh readme` exit 0.

### Task 6: The whole suite

- [ ] Run the whole suite and fix only what this change broke.

**Proof of done:** `bash tests/run.sh` exits 0, prints `all cases passed` and no `FAIL` line.

## Acceptance criteria, mapped

| Criterion | Task |
|---|---|
| A `tools` list is read and the config-keys check accepts it | 1, 2, 3 |
| The start script prints a TODO per missing tool, naming it | 2 |
| `/codeo:doctor` reports the same tools as a failure | 3 |
| All present, or no list: neither reports anything wrong | 2, 3 |
| codeo's `config.json` lists `shellcheck` and `python3` | 4 |
