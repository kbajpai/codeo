# Per-user, reversible gate mode switch Implementation Plan (#489)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A person can switch their own checkout between GitHub CI and local (+ macOS) testing, and back, without touching `.github/workflows/` or the committed `.codeo/config.json`; `codeo gate` and `/codeo:doctor` both honour it.

**Architecture:** A new per-user layer, `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json`, holds one object per lowercase `<owner>/<name>` with the keys `mode`, `macHost`, `macMode`, `prReview`. `gate.sh` resolves each setting as user layer, then the committed `gate.*` (the unchanged default), then the built-in default; `CODEO_GATE_MAC_HOST` still wins for `macHost`. A new `gate.sh config set|unset|show|get` reads and writes the file, and doctor asks `gate.sh config get mode` so doctor and the gate never disagree.

**Tech Stack:** bash 4.3+, `jq`, the project's `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`), shellcheck at the pinned version.

**Spec:** the decisions in `.codeo/489/plan.md` (Q1-Q7, answered by the engineer); no separate reference doc, the user-facing reference is the new section in `docs/gate.md` (Task 5).

## Global Constraints

No invariants document is configured for this project, so there is no invariant check; the constraints below are the project's own.

- The committed `gate.*` block stays the default layer and is not edited in this issue (Q6). `.github/workflows/` and `.github/rulesets/` are not edited (issue, out of scope).
- Per-user keys are exactly `mode`, `macHost`, `macMode`, `prReview`; `queueLabel` stays repository-wide (Q3). **No new environment variables** (Q3, read as the engineer's default; `CODEO_GATE_MAC_HOST` is unchanged and still beats the user layer). `tests/env-docs.test.sh` therefore needs no new entry.
- The gate trusts only settings on the gatekeeper's own machine: the user file is outside the repository, never copied into a trial tree, and a pull request's own `.codeo/config.json` is still never used (`docs/gate.md`, "What runs from where").
- `codeo gate settings` keeps its five exact lines when called with no flag; with `--sources` the same five lines each end in ` (<source>)` (Q7; annotating in place, not appending, so no key is printed twice). Existing `gate.*` error messages keep their exact wording.
- Doctor keeps today's behaviour per effective mode (Q5/Q4): `local` skips all seven `ruleset` rows, `github` runs them. The over-wide skip is a separate follow-up issue, filed by `/codeo:plan` (not a task here); not widened here.
- Every test isolates the user file: `tests/run.sh` exports a scratch `XDG_CONFIG_HOME`, and the gate and doctor fixtures set their own, so no developer's real settings leak into a run.
- No `SHA256SUMS` edit (`tools/release.sh prepare` writes it); template edits are followed by `bash scripts/containers.sh --stamp`.
- Documentation moved by this change: `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`, the `codeo gate` help and man page (both copies of each), and `changelog.d/489.md`. Task 5 and Task 4 own them. The `wiki` module is not enabled.
- Order: every task is proved by the `shell` suite in the issue's own checkout; there is no shared environment and so no `Needs lease:` task and no task for the engineer's own host (the lock's host is `container`).

## Review Focus

Inputs the issue implies that no acceptance criterion names, most likely to bite first, each pinned by a test in the owning task:

1. A hand-edited or corrupt user file. Invalid JSON or the wrong shape (a root or repository entry that is not an object): every command, `config` included, exits 2 naming the path and leaves the file untouched, because it may hold other repositories' settings; the fix is to edit or delete it. Valid JSON with one bad value (`"mode": "bogus"`, `""`, a number, `null`): the gate and doctor name the file and fail, and `config unset <key>` or `config set` repairs it (Task 1, Task 2, Task 3).
2. `HOME` and `XDG_CONFIG_HOME` both unset (a bare container, cron): reads see no user layer, `config set` refuses with a clear line (Task 1).
3. The repository's `owner/name` is mixed case in `.codeo/config.json` or two repositories share one user file: the key is lowercase and the other repository's object is never touched (Task 1).
4. A `macHost` containing quotes, spaces or `$(...)` is data, never shell: stored and printed literally, nothing executed (Task 1).
5. `gate.sh` started from a subdirectory or a linked worktree of the clone resolves the same user layer as from the root (Task 2).

---

## File Structure

| File | Responsibility |
|---|---|
| `lib/gate-user.sh` (new) | The user layer: path, repo key, validated get/set/unset/show. Sourced by `scripts/gate.sh` after `lib/env.sh`. |
| `scripts/gate.sh` | New `config` subcommand; `gate_settings` layers user over repo; `settings --sources`; `status` shows sources. |
| `scripts/doctor.sh` | The effective mode (user, else repo) drives the ruleset skip and the `gate` row. |
| `tests/gate-user.test.sh` (new) | Cases for the layer, the `config` command, precedence, switching back, coexistence, backward compatibility. |
| `tests/run.sh`, `tests/fixtures/gate-lib.sh`, `tests/fixtures/doctor-lib.sh` | Isolate `XDG_CONFIG_HOME` and clear the user file between cases. |
| `tests/doctor-3.test.sh` | Doctor cases for a user-selected mode; the pinned docs wording. |
| `lib/env.sh` | Header comment only: describe the user layer. |
| `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest`, `.devcontainer/README.md` | `codeo gate` help, man page, embedded man copy, stamps. |
| `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `changelog.d/489.md` | Documentation. |

```mermaid
flowchart TD
    A[gate.sh / doctor.sh start] --> B{CODEO_GATE_MAC_HOST set?}
    B -- "yes, for macHost only" --> M[macHost = env]
    B -- no --> C{key in user file<br/>for owner/name?}
    C -- yes --> U[value = user, source user]
    C -- no --> D{key in .codeo/config.json gate.*?}
    D -- yes --> R[value = repo, source repo]
    D -- no --> F[built-in default, source default]
    U --> V[validate with the same rules]
    R --> V
    F --> V
    M --> V
```

---

### Task 1: The user layer and `gate.sh config`

**Files:**
- Create: `lib/gate-user.sh`, `tests/gate-user.test.sh`
- Modify: `scripts/gate.sh`, `tests/run.sh`, `tests/fixtures/gate-lib.sh`

**Interfaces:**
- Produces (all in `lib/gate-user.sh`, sourced by `gate.sh`; messages go to stderr, start `codeo gate: `):
  - `gate_user_file` — prints `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json`; returns 1 when both variables are empty or unset.
  - `gate_user_repo_key` — prints the lowercase `<owner>/<name>` from `codeo_cfg .repo.owner` and `.repo.name`; returns 1 when either is missing.
  - `gate_check_value <key> <value>` — returns 0 when valid; otherwise prints the one-line reason to stdout and returns 1. Reasons are the exact existing texts: `gate.mode must be "github" or "local", not "<v>"`, `gate.macMode must be "off", "advisory" or "required", not "<v>"`, `gate.prReview must be "off", "advisory" or "required", not "<v>"`, `gate.macHost must not start with "-" (it is passed to ssh): <v>`; a key outside `mode macHost macMode prReview` gets `<key> is not a per-user setting (per-user: mode, macHost, macMode, prReview)`, and `queueLabel` gets `queueLabel is repository-wide; set it in .codeo/config.json`.
  - `gate_user_get <key>` — prints the value; returns 0 found, 1 absent (file, this repository's object or the key missing), 2 unusable. Unusable has two kinds. *Structural*: invalid JSON, a root that is not an object, or this repository's entry present but not an object. Every function here checks it, `set`, `unset` and `show` included, so none of them changes or discards a file it cannot read; the line is `codeo gate: user settings <path>: invalid JSON` or `…: expected an object`. *Per key*: one of the four keys present with a value that is not a non-empty string (`""`, a number, `null`); only `gate_user_get` and `show` judge it (`…: <key> must be a non-empty string`), and `set` and `unset` do not read values, so `config unset <key>` repairs it. A non-empty string that is not an allowed value (`"bogus"`) is returned as it is and rejected later by `gate_check_value`, with the existing message.
  - `gate_user_set <key> <value>`, `gate_user_unset <key>` — return 0, or 2 after printing the reason; write with `jq --arg` into a temp file in the same directory, inside a subshell `( umask 077; … )` so the sourcing script's umask is untouched, then `mv`; the directory is created if absent; unsetting the last key removes the repository's object and leaves `{}`; an empty value is refused (`use unset`).
  - `gate_user_show` — prints `file=<path>` then one `<key>=<value>` line per key set for this repository, in the order mode, macHost, macMode, prReview; with none set prints `file=<path>` and `none`.
- Produces (in `gate.sh`): `gate.sh config set <key> <value> | unset <key> | show | get <key>`. `config` is dispatched in `main` before `gate_settings`, so a broken setting never blocks `set` or `unset`. `get` is the form doctor uses: exit 0 value on stdout, 1 absent, 2 unusable. Wrong arity is exit 2 (usage). `get` is plumbing for doctor: it is described in `gate.sh`'s header comment and left out of the `codeo gate` help and man page, which list `set`, `unset` and `show`.

- [ ] **Step 1: Write the failing tests** in `tests/gate-user.test.sh`, modelled on `tests/gate-mac.test.sh` (source `tests/fixtures/gate-lib.sh`, a `cases=( … )` array, the same loop with `GATE_TRACE`, ending `all cases passed`). A helper `user_run <who> <args…>` runs `gate_run` with `XDG_CONFIG_HOME=$scratch/xdg-<who>`. Each case starts with `gate_setup '{"mode":"github"}'`. Cases and what they assert:
  - `t_config_set_show_unset_round_trip` — `config set mode local` exits 0; `config show` prints `file=<xdg>/codeo/gate.json` and `mode=local`; `config get mode` prints `local`; `config unset mode` exits 0; `config get mode` exits 1; `show` prints `none`.
  - `t_config_set_refuses_bad_values_and_unknown_keys` — `set mode remote` exits 2 with the exact `gate.mode must be "github" or "local", not "remote"`; `set macMode maybe`, `set prReview x` and `set macHost -oProxyCommand=x` exit 2; `set queueLabel q` exits 2 with `queueLabel is repository-wide; set it in .codeo/config.json`; `set colour red` exits 2 naming the per-user keys; `set mode ""` exits 2; the file does not exist after any refusal.
  - `t_config_key_is_lowercase_and_other_repositories_are_untouched` — with `repo.owner` `Acme` and `repo.name` `Shop` in the config, `set mode local` writes the object under `acme/shop`; seed the file first with an object for `other/repo`; after `set` and `unset` that object is byte-identical (`jq -S`).
  - `t_config_unset_of_the_last_key_leaves_valid_json` — the file parses with `jq empty` and holds no `acme/shop` object.
  - `t_config_works_when_a_repository_setting_is_invalid` — `gate_config '{"mode":"bogus"}'`; `config set mode github` and `config unset mode` still exit 0 (settings are not validated for `config`).
  - `t_config_refuses_without_home_or_xdg` — `env -u XDG_CONFIG_HOME -u HOME` for the call: `set mode local` exits 2 with a line naming `XDG_CONFIG_HOME` and `HOME`; `get mode` exits 1.
  - `t_config_names_an_invalid_user_file` — write `{not json` to the path; `show`, `get mode`, `set mode local` and `unset mode` all exit 2, the output contains the path and `invalid JSON`, and the file is byte-identical afterwards (`cmp`); after `rm` of the file `set` works.
  - `t_config_refuses_a_user_file_of_the_wrong_shape` — the contents `[]`, `"x"` and `{"acme/shop":"local"}`: `get mode`, `show`, `set mode local` and `unset mode` exit 2 with `expected an object`, the file unchanged each time; an entry for another repository that is not an object (`{"other/repo":"x"}`) does not stop `set` for this one.
  - `t_config_unset_repairs_a_bad_value` — for each of `{"acme/shop":{"mode":""}}`, `{"acme/shop":{"mode":123}}` and `{"acme/shop":{"mode":null}}`: `get mode` exits 2 with `mode must be a non-empty string`; `unset mode` exits 0 and `get mode` then exits 1; `set mode github` over the same content also exits 0 and `get mode` prints `github`; with `"mode":"bogus"`, `get mode` prints `bogus` (exit 0).
  - `t_sourcing_the_library_keeps_the_callers_umask` — in a subshell with `umask 022`, source `lib/gate-user.sh`, call `gate_user_set mode local`, then `umask` still prints `0022`, and the written file's mode is `600`.
  - `t_config_values_are_data_not_shell` — `set macHost 'h"$(touch pwned)'` exits 0; `get macHost` prints that exact string; no file `pwned` exists in `$work` or the current directory.
- [ ] **Step 2: Run to verify it fails** — `bash tests/gate-user.test.sh`. Expected: FAIL, the first case reports `unknown subcommand: config`.
- [ ] **Step 3: Implement `lib/gate-user.sh`** with the Interfaces above (house style: bash, `local` variables, no globals beyond the functions, `jq` for every read and write).
- [ ] **Step 4: Wire `gate.sh`** — `source "$gate_script_dir/../lib/gate-user.sh"` after `lib/env.sh`; add `cmd_config` and the `config` branch in `main` before `gate_settings` (it needs only `CODEO_PROJECT_ROOT` and the config's `repo.owner`/`repo.name`, so it dies `no usable .codeo/config.json` the way `gate_settings` does); add `config` to `usage`, to the `unknown subcommand` list and to the header comment.
- [ ] **Step 5: Isolate the user file in the harness.** In `tests/run.sh`, right after `logs=$(mktemp -d)`, add `mkdir -p "$logs/xdg"` and `export XDG_CONFIG_HOME="$logs/xdg"`; the existing `trap 'rm -rf "$logs"' EXIT` removes it (a second `mktemp` and `trap` would replace that trap and leak the directory). In `tests/fixtures/gate-lib.sh` add `"$scratch/xdg"` to the `rm -rf` list in `gate_setup`, so one case's user file never reaches the next.
- [ ] **Step 6: Run to verify it passes** — `bash tests/gate-user.test.sh` → `all cases passed`; `bash tests/run.sh gate` → exit 0 (the existing gate tests still pass).
- [ ] **Step 7: Commit** `lib/gate-user.sh scripts/gate.sh tests/gate-user.test.sh tests/run.sh tests/fixtures/gate-lib.sh` — `feat(gate): per-user settings file and codeo gate config (#489)`.

**Proof of done:** `bash tests/gate-user.test.sh` prints `all cases passed`, and `bash tests/run.sh gate` exits 0.

---

### Task 2: Layer the user settings into `gate.sh`; `--sources`; `status`

**Files:**
- Modify: `scripts/gate.sh`, `tests/gate-user.test.sh`

**Interfaces:**
- Consumes: `gate_user_get`, `gate_check_value` (Task 1).
- Produces: `gate_settings` sets, beside the existing `g_mode g_mac_host g_mac_mode g_pr_review g_label`, the globals `g_src_mode g_src_mac_host g_src_mac_mode g_src_pr_review g_src_label`, each one of `env`, `user`, `repo`, `default`. Precedence: `mode`, `macMode`, `prReview` are user, then repo, then default; `macHost` is `CODEO_GATE_MAC_HOST`, then user, then repo; `label` is repo, then default. A derived `macMode` (`required` with a host, else `off`) has source `default`. A user layer that exits 2 makes `gate_settings` die exit 2 with that message. `gate_settings` validates through `gate_check_value` and keeps `gate.macMode is "required" but gate.macHost (or CODEO_GATE_MAC_HOST) is not set`.
  `gate.sh settings [--sources]`: no flag prints the five existing lines unchanged; `--sources` prints the same five keys in the same order, each line ending ` (<source>)`: `mode=<v> (<source>)`, `macHost=…`, `macMode=…`, `prReview=…`, `label=…` (five lines, not ten); any other argument is exit 2 `settings takes only --sources`. `status` prints its five settings lines as `mode=<v> (<source>)` and so on, in its existing order.

- [ ] **Step 1: Write the failing tests** in `tests/gate-user.test.sh` (add to `cases`):
  - `t_no_user_file_changes_nothing` — for `gate_setup '{"mode":"local","macHost":"studio","macMode":"advisory"}'`, `settings` prints exactly `mode=local\nmacHost=studio\nmacMode=advisory\nprReview=off\nlabel=ready-to-merge`; with no config `gate` key it prints the five default lines `tests/gate.test.sh` `t_settings_defaults` pins.
  - `t_user_layer_beats_the_repository_per_key` — repo `{"mode":"github","macMode":"off","prReview":"off"}`; after `config set mode local`, `set macHost studio`, `set macMode advisory`, `set prReview advisory`, `settings` prints those four and `label=ready-to-merge`; `queueLabel` in the repo config is still honoured.
  - `t_switching_back_restores_the_repository_default` — `set mode local` then `unset mode`: `settings` shows the repo's `mode` again; and `set mode github` over a repo `local` makes `run 7` (merging) exit 2 with `gate.mode is "github"`.
  - `t_the_environment_still_beats_the_user_macHost` — `set macHost user-mac`; `CODEO_GATE_MAC_HOST=env-mac gate_run settings` prints `macHost=env-mac`, and `--sources` shows `macHost=env-mac (env)`.
  - `t_sources_flag_names_where_each_value_came_from` — a case mixing all four sources (mode user, macHost repo, prReview default, label repo/default, derived macMode default) and the exact five lines.
  - `t_settings_refuses_other_arguments` — `settings --bogus` exits 2 with `settings takes only --sources`.
  - `t_status_shows_the_source_beside_each_value` — `status` output contains `codeo gate: mode=local (user)` after `set mode local`, and `codeo gate: label=ready-to-merge (default)`.
  - `t_a_user_local_checkout_can_merge_where_the_repository_says_github` — repo `{"mode":"github"}`, `set mode local`, empty queue: `next` exits 0 with `queued: none`-style output (no refusal).
  - `t_two_users_coexist_on_one_repository` — in one `$work`, user `alice` sets `mode local` + `macHost studio` and user `bob` sets `mode github` (separate `XDG_CONFIG_HOME`s): `settings` for each prints its own mode; after both, `git -C "$work" status --porcelain` is empty and `.codeo/config.json` and `.github` are byte-identical to before; bob's `run 7` exits 2 while alice's `run 7 --dry-run` is not refused for mode.
  - `t_an_invalid_user_file_stops_every_gate_command` — `{not json` in the file: `settings`, `status`, `next` exit 2 naming the file; `config unset mode` after `rm` recovers.
  - `t_settings_resolve_from_a_subdirectory_and_a_worktree` — run `gate.sh settings` from `$work/.codeo` and from `git worktree add` of the clone; both print `mode=local` after `set mode local`.
  - `t_an_invalid_user_value_is_reported_like_a_repository_one` — hand-write `mode: "bogus"` into the file: `settings` exits 2 with the exact `gate.mode must be "github" or "local", not "bogus"`; then `config unset mode` exits 0 and `settings` works again.
  - `t_the_refusal_names_the_switch` — in `github` mode `run 7` exits 2 and stderr contains both `gate.mode is "github"; set it to "local"` and `codeo gate config set mode local`.
- [ ] **Step 2: Run to verify it fails** — `bash tests/gate-user.test.sh`. Expected: FAIL (`settings` ignores the user file; `--sources` unknown).
- [ ] **Step 3: Implement** the layering and the globals in `gate_settings`, `gate_print_settings` (takes an optional `--sources`), the `settings` dispatch and `cmd_status` as specified. Replace the inline `case` validations by `gate_check_value`, keeping messages byte-identical. `gate_require_local`'s message becomes `gate.mode is "$g_mode"; set it to "local" (codeo gate config set mode local, or gate.mode in .codeo/config.json) to use $1`; `tests/gate.test.sh` pins only its prefix `gate.mode is "github"; set it to "local"`, which still matches.
- [ ] **Step 4: Update the existing assertions** that pin `status` text: run `GATE_ONLY=status bash tests/gate.test.sh`, and change only the expected lines that gained `(<source>)`.
- [ ] **Step 5: Run to verify** — `bash tests/gate-user.test.sh` → `all cases passed`; `bash tests/run.sh gate` → exit 0.
- [ ] **Step 6: Commit** — `feat(gate): the per-user layer decides the gate's effective settings (#489)`.

**Proof of done:** `bash tests/gate-user.test.sh` prints `all cases passed`, and `bash tests/run.sh gate` exits 0.

---

### Task 3: Doctor follows the effective mode

**Files:**
- Modify: `scripts/doctor.sh`, `tests/doctor-3.test.sh`, `tests/fixtures/doctor-lib.sh`

**Interfaces:**
- Consumes: `gate.sh config get mode` (Task 1: exit 0 value, 1 absent, 2 unusable with a `codeo gate: …` line).
- Produces: after config is known usable (where `config_ok` is set) and before the ruleset fetch phase (`scripts/doctor.sh:212-217`), `gate_mode` is the user's `mode` when set, else the committed `gate.mode`; `gate_mode_src` is `user` or `repo`; `gate_user_err` holds the first line of a failed `config get`. The ruleset skip prints `not checked, gate.mode is local` unchanged when the source is `repo`, and `not checked, gate.mode is local (your user setting)` when `user`. The `gate` row is printed when `gate_user_err` is non-empty (`fail gate: <message without the "codeo gate: " prefix>`, the ruleset rows then use the committed mode), or when the effective mode is non-empty and not `github` as today. The `gate_user_err` branch is tested first inside the `gate` row block, so a corrupt file on a repository whose `gate.mode` is `local` prints exactly one `gate` row, not two.

- [ ] **Step 1: Write the failing tests** in `tests/doctor-3.test.sh` (add each name to `cases=(…)`; `tests/doctor-cases.test.sh` fails a function that is in neither array). `doctor-lib.sh` first exports `XDG_CONFIG_HOME="$work/xdg"`, `gate_cfg` (which every gate case calls first) also does `rm -rf "$work/xdg"`, so no case sees a previous case's file, and a helper `gate_user '<json object for the repo key>'` writes `$work/xdg/codeo/gate.json` under the key the healthy fixture's `repo.owner/repo.name` give, lowercase. Cases:
  - `doctor_gate_user_local_over_a_github_repository` — repo `gate.mode` `github`, user `mode local`: no `gh` rulesets read happens (the stub log has no `rules`/`rulesets` call), the seven `ruleset` rows say `not checked, gate.mode is local (your user setting)`, and a `gate` row is printed.
  - `doctor_gate_user_github_over_a_local_repository` — repo `local`, user `mode github`: no `gate` row, the ruleset rows are read as in `doctor_gate_github_mode_changes_nothing`.
  - `doctor_gate_row_takes_macmode_and_host_from_the_user_layer` — repo `local` with `macMode required`, user `macMode off`: the row says `no Mac` and `ssh` is never called (`SSH_LOG` empty).
  - `doctor_gate_user_file_invalid_is_a_gate_fail` — `{not json` in the file, with the repository mode `local` and again with `github`: the output has exactly one row for the `gate` check, `fail gate:` naming the path; doctor exits 1; rows other than gate behave as for the repository mode.
  - `doctor_gate_without_a_user_file_changes_nothing` — the existing `doctor_gate_*` cases keep passing untouched (this is the backward-compatibility proof; no new body, listed so it is run).
- [ ] **Step 2: Run to verify it fails** — `bash tests/doctor-3.test.sh`. Expected: FAIL in the first new case (`(your user setting)` absent).
- [ ] **Step 3: Implement** in `scripts/doctor.sh` as specified; update the header comment (`scripts/doctor.sh:24-28`) to say the mode is the effective one.
- [ ] **Step 4: Run to verify it passes** — `bash tests/doctor-3.test.sh` → `all cases passed`; `bash tests/run.sh doctor` → exit 0.
- [ ] **Step 5: Commit** — `feat(doctor): the gate row and the ruleset skip follow the user's mode (#489)`.

**Proof of done:** `bash tests/doctor-3.test.sh` prints `all cases passed`, and `bash tests/run.sh doctor` exits 0.

---

### Task 4: `codeo gate` help, man page and stamps

**Files:**
- Modify by hand: `templates/containers/.devcontainer/codeo` (the `gate)` help block only), `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, `tests/codeo-help.test.sh`
- Rewritten by the commands in Step 3, never edited by hand: the man page embedded in the template `codeo` (`tools/man-embed.sh`), `templates/containers.manifest` and the stamps (`--stamp`), and this repository's own `.devcontainer/codeo` and `.devcontainer/codeo.1` (`--force`)

The wrapper forwards `codeo gate …` to `gate.sh` unchanged, so only text changes. Follow `CONTRIBUTING.md`, "Editing a container template": edit the two templates, then regenerate. Find the text with `grep -n 'CODEO_GATE_MAC_HOST\|Merging needs' templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo.1`: the `gate)` help block (about line 411) and the `.1` page. The copy of the man page inside the template `codeo` is regenerated by `tools/man-embed.sh`, never hand-edited.

**Interfaces:**
- Produces, in all copies: the SYNOPSIS gains `| config set <key> <value> | config unset <key> | config show`; OPTIONS gains `config set|unset|show` (writes your own settings for this repository: mode, macHost, macMode, prReview; `show` lists them; unset returns to the repository's `gate.*`), and `settings --sources`; the DESCRIPTION's "Merging needs gate.mode "local" in .codeo/config.json" becomes "Merging needs the effective gate.mode to be "local": your own setting (codeo gate config set mode local), else .codeo/config.json"; EXIT STATUS 2 says `the effective gate.mode is not local`; ENVIRONMENT mentions `XDG_CONFIG_HOME` (where the per-user file lives). `.devcontainer/README.md`'s gate rows (lines near 276, 315, 326) are updated to match.

- [ ] **Step 1: Write the failing test** — in `tests/codeo-help.test.sh`, next to the existing `gate` assertions, assert that `codeo gate --help` output contains `config set` and `--sources`. Run `bash tests/run.sh codeo-help`; expected: FAIL on that assertion.
- [ ] **Step 2: Edit the two templates and the README** as specified.
- [ ] **Step 3: Regenerate, in this order** — `bash tools/man-embed.sh` (embeds the new `codeo.1` in the template `codeo`), `bash scripts/containers.sh --stamp` (next revision and the manifest), `bash scripts/containers.sh --force` (refreshes `.devcontainer/codeo` and `.devcontainer/codeo.1`), then `bash scripts/containers.sh --check`; expected: every file `ok`, exit 0.
- [ ] **Step 4: Run to verify** — `bash tools/man-embed.sh --check` → exit 0; `bash tests/run.sh codeo-help manpage man-embed template-manifest containers` → exit 0.
- [ ] **Step 5: Commit** — `docs(codeo-cli): codeo gate help and man page for the per-user switch (#489)`.

**Proof of done:** `bash tools/man-embed.sh --check` and `bash scripts/containers.sh --check` exit 0, and `bash tests/run.sh codeo-help manpage man-embed template-manifest containers` exits 0.

---

### Task 5: Documentation

**Files:**
- Modify: `docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `tests/doctor-3.test.sh`

What each page must say afterwards (describe what the system does; the why stays in `.codeo/489/plan.md`):

- **`docs/gate.md`** — a new `## Switching modes, per user` section after "Setting it up": the user file's path and shape (`${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json`, one object per lowercase `<owner>/<name>`), the four per-user keys and that `queueLabel` stays repository-wide, `codeo gate config set|unset|show`, switching to local (`config set mode local`, plus `macHost`/`macMode` for the Mac) and back (`config unset mode`, or `set mode github`), `settings --sources`, and the flowchart from this plan. A `### Several people on one repository` subsection: each person's mode is their own; GitHub CI keeps running for every pull request because the workflows are untouched; the gate's merge call succeeds only once GitHub has the required checks (or the account may bypass); the `ready-to-merge` label is the explicit hand-over to any gatekeeper, so a person in GitHub mode does not apply it and merges by hand; the lock is per clone, so two gatekeepers are not serialized; a fresh clone or issue container starts from the repository default because the file is per person per machine. Fix line 50, the `gate.mode` and `CODEO_GATE_MAC_HOST` sentences in "Setting it up" (the repository value is the default, your own setting beats it), the line-97 exit-2 text (`the effective gate.mode`), the line-110 trust paragraph (add: your user file is read only on the gatekeeper's machine and never copied into a trial tree), the line-126 Mac host sentence, and replace the `## Turning off the GitHub workflows` section's "disable them yourself" with: the gate never edits `.github/workflows/`; to stop using GitHub CI yourself, switch your own mode, which changes nothing for anyone else; disabling the workflows is a repository-wide decision for the owner.
- **`docs/configuration.md`** — the `gate.*` table rows keep their keys (the table is pinned to the key list; add no rows for the user file) but each of `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview` gains "the default; a person's own setting overrides it (see [gate](gate.md#switching-modes-per-user))", and the `gate.mode` row's `ruleset` sentence says the effective mode.
- **`docs/troubleshooting.md`** — the `**gate.**` entry: printed when the effective mode is not `github`, and for an unusable user file: invalid JSON or the wrong shape (`user settings <path>: invalid JSON`; `config` refuses to touch it, so edit or delete the file), or a key that is not a non-empty string (`codeo gate config unset <key>` repairs it); the seven `ruleset` rows' `not checked` text with the `(your user setting)` form; the keep-literal `**gate.**` heading (a test pins it).
- **`docs/skills.md`** — the doctor section: `and `gate`, printed only when the effective gate mode is `local` (your own setting, else `gate.mode`)`; update the literal in `doctor_gate_docs_name_the_row` (`tests/doctor-3.test.sh`) in the same step.
- **`docs/release-checklist.md`** (lines ~71-84) — "With `gate.mode` `"local"`" becomes "With the effective gate mode `local`".
- **`CONTRIBUTING.md`** (the local merge queue paragraph, ~line 77) — the shared `local` default still holds; add that a checkout that is not the gatekeeper (a macOS host, a container) can run `codeo gate config set mode github` so its doctor stops printing `fail gate`.

- [ ] **Step 1: Write the failing check** — change the literal in `doctor_gate_docs_name_the_row` to the new `docs/skills.md` wording and add `grep -q 'Switching modes, per user' docs/gate.md` and `! grep -q 'disable them yourself' docs/gate.md`. Run `bash tests/doctor-3.test.sh`. Expected: FAIL `docs/skills.md doctor section has no gate row`.
- [ ] **Step 2: Edit the pages** as specified. A flow is Mermaid; the precedence flowchart above goes in `docs/gate.md`, and a short sequence diagram (alice local, bob github, one pull request) goes in the coexistence subsection.
- [ ] **Step 3: Run to verify** — `bash tests/run.sh doctor-3 readme skills env-docs` → exit 0; `grep -rn 'disable them yourself' docs` prints nothing.
- [ ] **Step 4: Commit** — `docs: switching gate modes per user and several people on one repository (#489)`.

**Proof of done:** `bash tests/run.sh doctor-3 readme skills env-docs` exits 0, and `grep -rn 'disable them yourself' docs` prints nothing.

---

### Task 6: Changelog fragment, `env.sh` header, full run

**Files:**
- Create: `changelog.d/489.md`
- Modify: `lib/env.sh`

- [ ] **Step 1: Write `changelog.d/489.md`** in the house format (`changelog.d/487.md` is the model): header lines `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, then bullets each ending `(#489)`: the per-user switch and `codeo gate config`, `settings --sources`, doctor following the effective mode.
- [ ] **Step 2: Update the `lib/env.sh` header** (`gate{…}` entry, ~lines 73-80): add that a person's own `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json` (keys mode, macHost, macMode, prReview) overrides these per user, and that `lib/gate-user.sh` reads it.
- [ ] **Step 3: Run the whole suite and the lint** — `bash tests/run.sh` → exit 0; `bash tools/shellcheck.sh` → exit 0 with no findings. Its exit codes are shellcheck's own (0 clean, 1 findings, 2 usage or not installed); the gate's exit 4 is a different thing. Check the pin: `bash tools/shellcheck.sh --pin` prints the pinned version and `shellcheck --version` must equal it; `tests/shellcheck.test.sh` prints `skipped (shellcheck … is not the pinned …)` when it does not, and that is reported, never counted as a pass.
- [ ] **Step 4: Commit** — `docs: changelog fragment and env.sh note for the per-user gate switch (#489)`.

**Proof of done:** `bash tests/run.sh` exits 0, and `bash tools/shellcheck.sh` exits 0.

---

## Self-review

- **Acceptance criteria.** Switch and back without touching workflows or shared config: Tasks 1-2 (`t_switching_back…`, `t_two_users_coexist…` assert both files are byte-identical). Two users, different modes: `t_two_users_coexist_on_one_repository`. `settings`, `status`, `run|next|watch` and doctor reflect the user's setting: Tasks 2-3 (`next` in `t_a_user_local_checkout…`, `run` refusal in `t_switching_back…`; `watch` shares `gate_require_local` with `next`, so it is covered by the same function and a refusal check is added to `t_switching_back…`). Backward compatibility: `t_no_user_file_changes_nothing` and the untouched `doctor_gate_*` cases. Documentation: Tasks 4-5. Tests for switching, switching back, coexistence, compatibility: Tasks 1-3.
- **Type consistency.** `gate_user_get` returns 0/1/2 everywhere it is used (Task 2's `gate_settings`, Task 3's `config get` call); the globals `g_src_*` are defined in Task 2 and used by `status` and `--sources` only.
- **Proportion.** Six tasks; the code is described by signatures, tests and exact messages, not bodies.
