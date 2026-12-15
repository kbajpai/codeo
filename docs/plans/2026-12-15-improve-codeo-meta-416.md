# Improve `/codeo:meta`: pool role, live context, a cheaper skill and polish — Implementation Plan (#416)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `scripts/meta.sh` shows the pool role and pool host name a container was created on, a live second table of what the container, sandbox or host is like now, useful local facts on a host checkout, `--help`, and cleaner values; `/codeo:meta` runs on `haiku` without reading `docs/handoff.md`.

**Architecture:** Two scripts and one skill. `codeo-host.sh` learns three things: two new record keys (`pool_role`, `pool_name`), a clean `wifi=none` for a wired Linux host, and a third source, `--source host`, that prints a live record with no container or image. `meta.sh` renders one record in one of three modes and always ends with a live `Fact | Value` table read when the command runs; the host snapshot table keeps its shape and gains two rows. The skill only relays the output.

```mermaid
flowchart TD
    A["meta.sh [record]"] --> B{"record readable?"}
    B -->|yes| C["snapshot table (15 rows, ⚠️ on stale-prone rows with a real value)<br/>+ live table: This container, now / This sandbox, now"]
    B -->|exists, unreadable| D["No host record: … cannot be read."]
    B -->|no| E{"sandbox marker, /.dockerenv<br/>or /run/.containerenv?"}
    E -->|yes| F["recovery hint (unchanged)<br/>+ live table"]
    E -->|no, a host checkout| G["codeo-host.sh capture --source host<br/>→ This host, now (11 rows, no marks)<br/>+ This checkout, now (Checkout, codeo)"]
    G -->|script absent or silent| H["'Host facts unavailable' line<br/>+ checkout table alone"]
```

**Tech Stack:** Bash (`codeo-host.sh` stays bash 3.2 portable; `meta.sh` uses plain bash with no associative arrays), the `shell` suite (`bash tests/run.sh`), ShellCheck 0.11.0 through `tools/shellcheck.sh`.

**Spec:** none — issue #416 is the specification and the reasoning is in this header and `.codeo/416/plan.md`. The standing page that describes the behaviour afterwards is `docs/skills.md` (the `meta` section).

**Decisions** (Q1-Q3 answered by the engineer, all option (a); the rest are the plan's calls, open at the gate).

| Choice | Decision | Rejected, and why |
|---|---|---|
| Skill model (Q1) | `model: haiku`; the closing block's labels written in the skill, `docs/handoff.md → Closing block` kept as a pointer "not to be read" | `sonnet` with the block inlined (dearer for a relay job, and unlike `doctor`) |
| Output shape (Q2) | Two tables: the host snapshot (`Fact \| Value \| Likely stale`, 15 rows) and a live `Fact \| Value` table headed `This container, now` / `This sandbox, now` | One table with live rows appended (live and snapshot facts of the same name, such as `Memory` and `Memory limit`, would sit side by side with only wording to tell them apart) |
| Host checkout (Q3) | `codeo-host.sh capture --source host`, rendered by the same code; the checkout table beneath; the checkout table alone when the script is absent | Checkout facts only (leaves "which machine" unanswered); probing the host inside `meta.sh` (a second copy of every probe) |
| Pool facts | `pool_role` = `controller`, `worker` or `none`; `pool_name` = the serve name, `unnamed` when a role has none, `none` when `pool_role` is `none`. Read from `serve.conf` by the rule `machine_role` in `codeo-pool.sh` uses | Leaving `pool_name` unrecorded on a host with no pool (`meta.sh` would then say `unknown: not recorded` for a fact that is known to be absent) |
| `wifi=none` | A Linux host with at least one non-`lo` interface and none wireless records `wifi=none`, without running `iwgetid` or `nmcli` | Keeping `unknown: neither iwgetid nor nmcli …` (reads as a failure on a wired host); `none` on a host with no `/sys/class/net` (no evidence, so the old probes run) |
| ⚠️ | Only on `Host OS`, `Engine`, `LAN IP`, `Wi-Fi` rows whose value is neither `none` nor starts `unknown:` | Marking every value (a fact that was never read cannot have gone stale) |
| Missing record in a container or sandbox | Recovery hint unchanged, **then** the live table (my call: the live facts need no record) | Hint alone (throws away what can be read) |
| Unknown option | `meta.sh --bogus` exits 2 with one usage line on stderr; this is the only non-zero exit | Treating it as a record path (the bug the issue names) |
| Pool split | One pull request: the new keys and their display are not useful apart | Two (record, then display) |

## Global Constraints

- No invariants document is configured for this project, so there is no invariants check; the constraints below are the issue's and the project's own conventions.
- `meta.sh` and `codeo-host.sh` never `eval` or `source` a record or `serve.conf`; every value from either is read with a line loop. Every Markdown cell goes through `codeo_md_cell` (escapes `|` and `\`).
- `codeo-host.sh` stays bash 3.2 and macOS portable: no associative arrays, `mapfile`, `${v,,}` or `[[ -v ]]`; only builtins on the capture path besides the probed commands.
- No network call and no public address, anywhere. `meta.sh` stays read-only: it never writes or refreshes `~/.codeo-host`, and the only program it runs is `codeo-host.sh capture --source host` on a host checkout, `role.sh` and `image-check.sh` (both local).
- Every new seam is a `CODEO_*` variable documented in the script's help (`tests/script-help.test.sh` checks it): `CODEO_SERVE_HOME` and `CODEO_HOME` (where `serve.conf` lives, the names `codeo-pool.sh` already uses) and `CODEO_SYS_NET` (default `/sys/class/net`) for `codeo-host.sh`; `CODEO_HOST` (the host-record script, the name the launchers already use), `CODEO_CGROUP` (default `/sys/fs/cgroup`) and `CODEO_NOW` (epoch seconds) for `meta.sh`.
- `templates/containers/.devcontainer/codeo-host.sh` and `.devcontainer/codeo-host.sh` stay byte-identical, re-stamped once in Task 4 (`CONTRIBUTING.md`: `bash scripts/containers.sh --stamp`, then `--force`, with `templates/containers.manifest` rewritten). `bash tools/shellcheck.sh` stays clean.
- Skills under `skills/**` and `tests/*-skill.test.sh` are the exclusive resource `skill:meta` for this plan.
- **Documentation moved:** `docs/skills.md` (meta section, with a diagram), `docs/setting-up.md` (host record paragraph), `.devcontainer/README.md` (record keys, and the capture diagram if it lists them), `.sbx/README.md` (the sandbox wording and keys), Task 10. `docs/handoff.md` does not change (meta's next goal is still "nothing further") and there is no `wiki` module.
- Order: every task is proved by the `shell` suite in this checkout; no task needs a lease (`environment.resource` is unset) or runs on the engineer's own host.
- Proofs: each task is proved by its own test file run as `bash tests/<file>` (the way `tests/run.sh` runs it), expected output `all cases passed`; the suite has no `filter`, so Task 11 runs the whole `bash tests/run.sh`.

## Review Focus

1. A record written before this change (no `pool_role`, `pool_name`, or `wifi=none`) renders every row, `unknown: not recorded` where a key is missing, with no error — Task 5.
2. cgroup v1 `memory.limit_in_bytes` at the uncapped sentinel (`9223372036854771712`) and v2 `memory.max` of `max` show no limit row; a non-numeric value shows none either — Task 7.
3. A `pool_name` holding `|` or `\` stays one cell — Task 5.
4. Host mode with `codeo-host.sh` absent, silent, or exiting non-zero prints the unavailable line and still the checkout table — Task 8.
5. `serve.conf` with CRLF line endings, an unknown `role=` value, or `role=worker` with no `name=` — Task 2.
6. `meta.sh -h` after a record path, `--`, and two record paths — Task 3.

## File Structure

- Modify `.devcontainer/codeo-host.sh` — Tasks 1-3; copied to `templates/containers/.devcontainer/codeo-host.sh` in Task 4.
- Modify `.devcontainer/scripts/devcontainer-start.sh`, `templates/containers.manifest` — Task 4.
- Modify `scripts/meta.sh` — Tasks 3, 5-8.
- Modify `skills/meta/SKILL.md` — Task 9.
- Modify `tests/host.test.sh`, `tests/devcontainer.test.sh`, `tests/meta.test.sh`, `tests/script-help.test.sh`, `tests/meta-skill.test.sh`, `tests/closing-block.test.sh` — the task whose behaviour each pins.
- Modify `docs/skills.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `.sbx/README.md` — Task 10.
- Create `changelog.d/416.md` — Task 11.

Each test case is a function in its file's case list (`cases=( … )` in `tests/host.test.sh`; the neighbouring style in the others); `fail`, `has`, `want`, `hs_setup`, `hs_capture` and `run` are the files' own helpers — read them first.

---

### Task 1: `codeo-host.sh capture --source host`

**Files:** Modify `.devcontainer/codeo-host.sh`, `tests/host.test.sh`, `tests/script-help.test.sh`.

**Interfaces:**
- Produces: `capture` accepts `--source host`; with it `--name` and `--image` are optional and `container=` and `image=` lines are omitted when not given (given, they print as today); `--late` with `--source host` is a usage error. The record's `source=host`. Every other source still requires both options. The usage line, header comment and help text read `--source host-command|sandbox|host`.

- [ ] **Step 1: Write the failing tests** in `tests/host.test.sh`: `t_host_source_needs_no_name_or_image` (capture with `--source host` only: status 0, `source=host`, no `container=` and no `image=` line, `host_name=` present); `t_host_source_keeps_a_given_name` (`--name n --image i --source host` prints both); `t_host_source_refuses_late` (status 2, no record); `t_other_sources_still_need_name_and_image` (`--source sandbox` alone is status 2). In `tests/script-help.test.sh`, change the `codeo-host.sh` bad-invocation data only if it names the old `--source` set.
- [ ] **Step 2: Run** `bash tests/host.test.sh` — Expected: the four new cases FAIL (`--source host` is a usage error today).
- [ ] **Step 3: Implement** in `capture()`: accept `host` in the `--source` check, require `got_name && got_image` only when `source != host`, and print the two lines only when given or `source != host`. Update `usage`, the header comment and `help_text`.
- [ ] **Step 4: Proof** `bash tests/host.test.sh && bash tests/script-help.test.sh` — `all cases passed` twice.
- [ ] **Step 5: Commit** (`git add .devcontainer/codeo-host.sh tests/host.test.sh tests/script-help.test.sh`).

### Task 2: `pool_role` and `pool_name` in the record

**Files:** Modify `.devcontainer/codeo-host.sh`, `tests/host.test.sh`, `tests/script-help.test.sh`.

**Interfaces:**
- Consumes: Task 1's capture.
- Produces: two keys printed right after `host_name`, so the order is `captured source [after_creation] [container image] host_name pool_role pool_name host_user host_os host_arch host_cpus host_memory engine lan_ip wifi`. `fact_pool` (sets `pool_role`, `pool_name`) reads `serve.conf` under `${CODEO_SERVE_HOME:-${CODEO_HOME:-${HOME:-}/codeo}}` with a line loop, a trailing CR dropped, by the first-match rule of `machine_role` in `codeo-pool.sh`: `role=` of `controller` or `worker` (any other value ignored); else `kind=installed` or a `serve.known_hosts` file there → `controller`; else `name=local` → `controller`; else any `name=` → `worker`; else none. `pool_role` is `controller`, `worker` or `none` (no file, unreadable, or nothing matched). `pool_name` is the cleaned `name=` value, `unnamed` when a role is set and `name=` is empty or absent, and `none` exactly when `pool_role` is `none`. The function's comment says it is a copy to keep in step with `codeo-pool.sh`.

- [ ] **Step 1: Write the failing tests** in `tests/host.test.sh`, each with `CODEO_SERVE_HOME` pointing into the scratch dir: `t_pool_none_without_serve_conf` (`pool_role=none`, `pool_name=none`); `t_pool_controller_from_name_local`; `t_pool_worker_from_a_name`; `t_pool_role_key_wins_over_name` (`role=worker` with `name=local` is `worker`); `t_pool_unknown_role_value_is_ignored` (`role=boss`, `name=b1` is `worker`); `t_pool_installed_kind_is_controller`; `t_pool_known_hosts_file_is_controller`; `t_pool_worker_without_a_name_is_unnamed` (`role=worker` alone: `pool_role=worker`, `pool_name=unnamed`); `t_pool_conf_with_crlf` (every value free of `\r`). Update `t_macos_record_has_every_key_in_order` and the Linux twin to the new key order, and make `hs_capture` export `CODEO_SERVE_HOME=$hs_dir/no-serve` by default so no case reads the real machine.
- [ ] **Step 2: Run** `bash tests/host.test.sh` — Expected: FAIL on the nine new cases and the key-order cases.
- [ ] **Step 3: Implement `fact_pool()`** in `.devcontainer/codeo-host.sh` and call it between `fact_name` and `fact_user` in `capture()`. Document `CODEO_SERVE_HOME` and `CODEO_HOME` under ENVIRONMENT in `help_text` and add both names to the `codeo-host.sh` line of `tool_env` in `tests/script-help.test.sh`.
- [ ] **Step 4: Proof** `bash tests/host.test.sh && bash tests/script-help.test.sh` — `all cases passed` twice.
- [ ] **Step 5: Commit.**

### Task 3: `wifi=none` on a wired Linux host, and `meta.sh --help`

Two small independent edits that each end in a test; they share a commit because neither is worth a reviewer's gate alone.

**Files:** Modify `.devcontainer/codeo-host.sh`, `scripts/meta.sh`, `tests/host.test.sh`, `tests/meta.test.sh`, `tests/script-help.test.sh`.

**Interfaces:**
- Produces (host): in `fact_wifi`'s non-macOS branch, before the `iwgetid`/`nmcli` probes: list `${CODEO_SYS_NET:-/sys/class/net}`; when it has at least one entry that is not `lo`, and no entry has a `wireless` or `phy80211` subdirectory, the value is `none` and no probe runs; otherwise the branch is unchanged. Document `CODEO_SYS_NET` in the help and in `tool_env`.
- Produces (meta): `meta.sh -h` / `--help` print a help text with the seven sections `NAME SYNOPSIS DESCRIPTION OPTIONS EXIT STATUS ENVIRONMENT EXAMPLES` (as `codeo-host.sh`'s does) and exit 0 before any record is read; `--` ends options; any other argument starting `-` is a usage error (one `usage:` line and `Try 'meta.sh --help'` on stderr, exit 2); more than one record path is a usage error. `scripts/meta.sh` joins `tools` in `tests/script-help.test.sh` with data in the `tool_*` functions beside `codeo-host.sh`'s. The `captured= source= …` line (SC1007) becomes a reset of each variable that ShellCheck accepts (a `reset_facts` function using `printf -v`, or one assignment per line).

- [ ] **Step 1: Write the failing tests.** `tests/host.test.sh`: `t_wired_linux_host_records_wifi_none` (a `CODEO_SYS_NET` with `eth0/` only, stubs for `iwgetid` and `nmcli` that log into `calls`: `wifi=none` and `calls` empty), `t_wireless_interface_keeps_the_probes` (`wlan0/wireless/` present: the old `unknown: neither iwgetid nor nmcli reported a network` path), `t_loopback_only_is_no_evidence` (`lo/` alone: old path), `t_missing_sys_net_is_no_evidence`. Make `hs_capture` default `CODEO_SYS_NET` to a missing directory so the existing Wi-Fi cases (lines ~311-384) stay as they are. `tests/meta.test.sh`: `help_exits_zero_and_is_not_a_record` (`-h` and `--help` print `NAME` and exit 0, also when a record path precedes them, and read no record), `bad_option_is_a_usage_error` (exit 2, nothing on stdout), `double_dash_ends_options` (`-- "$record"` reads the record), `two_paths_are_a_usage_error`.
- [ ] **Step 2: Run** `bash tests/host.test.sh; bash tests/meta.test.sh; bash tests/script-help.test.sh` — Expected: the new cases FAIL.
- [ ] **Step 3: Implement** both edits as above; `meta.sh` runs its option loop before reading anything.
- [ ] **Step 4: Proof** `bash tests/host.test.sh && bash tests/meta.test.sh && bash tests/script-help.test.sh && bash tools/shellcheck.sh scripts/meta.sh .devcontainer/codeo-host.sh` — `all cases passed` three times and no ShellCheck output (the SC1007 at the old `scripts/meta.sh:41` is gone).
- [ ] **Step 5: Commit.**

### Task 4: the placeholder record, and the template copy

**Files:** Modify `.devcontainer/scripts/devcontainer-start.sh`, `tests/devcontainer.test.sh`, `templates/containers/.devcontainer/codeo-host.sh`, `templates/containers.manifest` (and the stamp lines they carry).

**Interfaces:** the VS Code placeholder record (`source=dev-container`) lists `pool_role` and `pool_name` after `host_name`, each reading `unknown: VS Code started this container, and nothing of codeo's ran on the host`, so its key order matches a real record.

- [ ] **Step 1: Write the failing test:** in `tests/devcontainer.test.sh` change the key list at the placeholder case (lines ~938-941) to `captured source container image host_name pool_role pool_name host_user host_os host_arch host_cpus host_memory engine lan_ip wifi`.
- [ ] **Step 2: Run** `bash tests/devcontainer.test.sh` — Expected: FAIL on the key order.
- [ ] **Step 3: Implement** the key list in `devcontainer-start.sh`'s `for host_key in …` loop. Confirm `cmp .devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-host.sh` differed only by this plan's edits (it was identical before Task 1; `git diff` the template to be sure), `cp` the edited script over the template, then `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`.
- [ ] **Step 4: Proof** `bash tests/devcontainer.test.sh && bash tests/template-manifest.test.sh && bash tests/containers.test.sh && bash scripts/containers.sh --check` — `all cases passed` three times and `--check` exits 0.
- [ ] **Step 5: Commit** the five changed paths by name.

### Task 5: the host snapshot table — pool rows, marks, sandbox wording, age

**Files:** Modify `scripts/meta.sh`, `tests/meta.test.sh`.

**Interfaces:**
- Produces: the snapshot table has the 15 rows `Captured`, `Created by` (`Recorded by` for a late record), `Container`, `Image`, `Host name`, `Pool role`, `Pool host`, `Host user`, `Host OS`, `Architecture`, `CPUs`, `Memory`, `Engine`, `LAN IP`, `Wi-Fi`; `Pool role` reads key `pool_role`, `Pool host` reads `pool_name`; a missing key reads `unknown: not recorded`. `row <fact> <value> [stale]` prints the `⚠️` only when the value is not `none` and does not start `unknown:`. With `source=sandbox`, the heading is `Host that created this sandbox` (late: `Host record, written after this sandbox was created`), the late note says `after the sandbox already existed`, and the footer says `when the sandbox was created` / `after the sandbox was created`; every other source keeps "container". `age_text <captured-utc>` prints `just now` (under a minute), `<n> minute(s) ago`, `<n> hour(s) ago` or `<n> day(s) ago`, singular at 1, and nothing for a value that is not `YYYY-MM-DDTHH:MM:SSZ` or lies in the future; "now" is `${CODEO_NOW:-$(date +%s)}`; the epoch is computed in bash from the date fields (no `date -d`, so BSD and GNU agree). The `Captured` cell is `<value> (<age>)` when an age prints.

- [ ] **Step 1: Write the failing tests** in `tests/meta.test.sh` (extend `write_record` with `pool_role=worker` and `pool_name=buildbox-2`): `prints_every_fact_and_the_capture_time` becomes fifteen rows with the two new ones after `Host name`; `pool_rows_of_an_old_record` (a record without the keys: both rows read `unknown: not recorded`, exit 0); `pool_none_is_a_clean_value` (`pool_role=none`, `pool_name=none`: both rows read `none`, no `unknown`); `pool_name_is_escaped` (`pool_name=a|b\c` shows `a\|b\\c` in one cell); `no_warning_on_none_or_unknown` (`wifi=none` and `lan_ip=unknown: x` rows end `| |`; `wifi=HomeNet` keeps `| ⚠️ |`); `sandbox_source_says_sandbox` (heading, late note and footer, and no `container` in them); `captured_shows_its_age` (`CODEO_NOW` three days later: `2026-11-28T10:15:30Z (3 days ago)`; `CODEO_NOW` one minute earlier than captured: no suffix); update the existing marker, footer and late-note cases (lines ~88-137) to the same rules.
- [ ] **Step 2: Run** `bash tests/meta.test.sh` — Expected: FAIL on these cases.
- [ ] **Step 3: Implement** in `scripts/meta.sh`: read `pool_role` and `pool_name` in the parse loop, the two rows, the mark rule in `row`, a `noun` variable (`sandbox` or `container`) used by the three texts, and `age_text`. Update the header comment's row and marker description.
- [ ] **Step 4: Proof** `bash tests/meta.test.sh` — `all cases passed`.
- [ ] **Step 5: Commit.**

### Task 6: restructure `meta.sh` into render functions

A behaviour-preserving step that Tasks 7 and 8 rely on; it carries its own test so a reviewer can reject it alone.

**Files:** Modify `scripts/meta.sh`, `tests/meta.test.sh`.

**Interfaces:**
- Produces: `parse_record <file>` (sets the fact variables; reads with the line loop, tolerates CRLF), `render_snapshot` (heading, late note, three-column table, footer — Task 5's output), `render_host_table` (two-column `Fact | Value` table of the host rows, for Task 8), `render_live <noun>` (the live table: Task 7). `render_snapshot` and `render_host_table` share one row-printing function; the snapshot path's output is byte-identical to Task 5's.

- [ ] **Step 1: Write the failing test** `output_is_unchanged_by_the_restructure`: golden-compare `meta.sh "$record"` to a heredoc of the exact Task 5 output for the fixture record, with `CODEO_NOW` set.
- [ ] **Step 2: Run** `bash tests/meta.test.sh` — Expected: the golden case PASSES already (it pins Task 5 so the refactor is safe); if it fails, Task 5's output is not what the golden says and the golden is corrected first.
- [ ] **Step 3: Implement** the four functions and have the top level call them in the order of the diagram.
- [ ] **Step 4: Proof** `bash tests/meta.test.sh && bash tools/shellcheck.sh scripts/meta.sh` — `all cases passed`, no findings.
- [ ] **Step 5: Commit.**

### Task 7: the live table in a container or sandbox

**Files:** Modify `scripts/meta.sh`, `tests/meta.test.sh`, `tests/script-help.test.sh`.

**Interfaces:**
- Produces: after the snapshot's footer, a blank line, the heading `This container, now` (`This sandbox, now` when `noun=sandbox`), a blank line and a `| Fact | Value |` / `|---|---|` table whose rows appear only when their source answers, in this order:
  - `Memory limit` — cgroup v2 `$CODEO_CGROUP/memory.max`, else v1 `$CODEO_CGROUP/memory/memory.limit_in_bytes`; shown only when the value is all digits, at most 18 digits (anything longer is the uncapped sentinel), as `<n> GiB` rounded to one decimal, the `.0` dropped (`4294967296` → `4 GiB`, `1610612736` → `1.5 GiB`); `max` or non-numeric shows no row.
  - `CPU limit` — v2 `cpu.max` as `<quota> <period>`, shown as `<quota/period> CPUs` to one decimal, `.0` dropped; `max` shows no row.
  - `Checkout` — from `role.sh` of the plugin's own `.devcontainer/scripts/` (`bash <plugin>/.devcontainer/scripts/role.sh .`, cwd): `issue:<N>` reads `issue #<N>`, any other token verbatim; ` on <branch>` appended when `git rev-parse --abbrev-ref HEAD` gives one; with no role but a branch, `branch <branch>`; nothing when cwd is not in a repository or `role.sh` exits non-zero and there is no branch.
  - `codeo` — `.version` of `<plugin>/.claude-plugin/plugin.json`, read with `sed` (no `jq` needed), `<plugin>` being `$(dirname "$0")/..`.
  - `Image freshness` — the one line `image-check.sh .` prints, verbatim.
  The same table follows the recovery hint when a container or sandbox has no record (Task 8's diagram, `F`). `CODEO_CGROUP` is documented in the help and in `tool_env`.

- [ ] **Step 1: Write the failing tests** in `tests/meta.test.sh`, each with a `CODEO_CGROUP` fixture under scratch: `live_table_follows_the_snapshot`; `memory_limit_from_cgroup_v2` (4294967296 → `| Memory limit | 4 GiB |`, `1610612736` → `1.5 GiB`); `memory_max_word_shows_no_row`; `memory_limit_from_cgroup_v1`; `v1_uncapped_sentinel_shows_no_row` (`9223372036854771712`); `non_numeric_limit_shows_no_row`; `cpu_limit_from_cpu_max` (`150000 100000` → `1.5 CPUs`, `max 100000` → no row); `checkout_row_in_a_clone` (a scratch git repo on `main` in a folder `codeo-home` with `.codeo/config.json` `{"codename":"codeo"}`, container markers set by the `CODEO_DOCKERENV` seam: `| Checkout | home on main |`; a `.codeo/active` for 416 and folder `codeo-416`: `issue #416 on …`); `no_checkout_row_outside_a_repository`; `codeo_version_row` (matches `plugin.json`); `sandbox_heading_for_a_sandbox_record`; `live_table_after_the_missing_record_hint` (container and sandbox cases: the hint line first, then the live table). Update the existing no-record cases (hint lines unchanged) to expect the table after them.
- [ ] **Step 2: Run** `bash tests/meta.test.sh` — Expected: FAIL on the new cases.
- [ ] **Step 3: Implement `render_live <noun>`** and the helpers `gib_text <bytes>` and `cpu_text <quota> <period>`; call it from the record path and the two hint paths. Document `CODEO_CGROUP` and `CODEO_NOW` under ENVIRONMENT and add both to `tool_env`.
- [ ] **Step 4: Proof** `bash tests/meta.test.sh && bash tests/script-help.test.sh && bash tools/shellcheck.sh scripts/meta.sh` — `all cases passed` twice, no findings.
- [ ] **Step 5: Commit.**

### Task 8: a host checkout prints local facts

**Files:** Modify `scripts/meta.sh`, `tests/meta.test.sh`.

**Interfaces:**
- Consumes: Task 1's `--source host`, Task 6's `parse_record`, `render_host_table`, Task 7's `render_live`.
- Produces: with no record and no sandbox marker, `/.dockerenv` or `/run/.containerenv`, `meta.sh` prints, in order: the line `No host record: no record, sandbox marker, /.dockerenv or /run/.containerenv was found here, so this is a host checkout; the facts below were read from this machine now.`; a blank line; `This host, now`; a blank line; the two-column host table (`Host name`, `Pool role`, `Pool host`, `Host user`, `Host OS`, `Architecture`, `CPUs`, `Memory`, `Engine`, `LAN IP`, `Wi-Fi`; no `Captured`, `Created by`, `Container`, `Image` and no marks); a blank line; `This checkout, now`; a blank line; the live table with only `Checkout` and `codeo` rows. The host facts are the output of `bash "${CODEO_HOST:-<plugin>/.devcontainer/codeo-host.sh}" capture --source host`, parsed with `parse_record` from a temp file or a here-string, never evaluated. When the script is not a readable file, exits non-zero or prints nothing, the host section is the one line `Host facts unavailable: <path> was not found, did not run or printed nothing.` and the checkout table still prints. Always exit 0.

- [ ] **Step 1: Write the failing tests** with a stub `CODEO_HOST` script that prints a canned `source=host` record: `host_checkout_prints_local_facts` (every row above present, no `Container` row, no `⚠️`, heading texts exact); `host_checkout_without_the_script` (`CODEO_HOST` points at a missing file: the unavailable line and the checkout table); `host_checkout_with_a_silent_script`; `host_checkout_with_a_failing_script`; `host_values_are_escaped` (a stub value `a|b`); `host_mode_never_runs_when_a_record_exists` (the stub logs its calls; a readable record leaves the log empty); `container_without_a_record_never_runs_the_script` (same for the container and sandbox hint cases). Update the existing "empty HOME, no repository" case from the old one-line answer to the host-checkout output.
- [ ] **Step 2: Run** `bash tests/meta.test.sh` — Expected: FAIL on the new cases and the updated one.
- [ ] **Step 3: Implement** the third branch of the top-level flow; keep the `exists but cannot be read` line first and unchanged.
- [ ] **Step 4: Proof** `bash tests/meta.test.sh && bash tools/shellcheck.sh scripts/meta.sh` — `all cases passed`, no findings.
- [ ] **Step 5: Commit.**

### Task 9: the skill runs on `haiku` and writes its own closing block

**Files:** Modify `skills/meta/SKILL.md`, `tests/meta-skill.test.sh`, `tests/closing-block.test.sh`.

**Interfaces:** the skill keeps its frontmatter name, description (with its triggers), the precedence line, the Engine cue paragraph and the run line; sets `model: haiku`; and ends with the closing block written out (`**Done:**`, `**Next goal:**`, `**Steps:**`) as `skills/doctor/SKILL.md` does, with the pointer `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block defines it, and it is not to be read`. meta's next goal is nothing further: one step, `Carry on with what you were doing; run /codeo:meta again to re-read the live facts.` The skill says the output now has a snapshot table and a live table and is reported verbatim.

- [ ] **Step 1: Write the failing tests.** `tests/meta-skill.test.sh`: `model: haiku` (replacing the sonnet line), the three labels present, `Read the template` and `Read tool` absent, the `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block` citation kept. `tests/closing-block.test.sh`: the "doctor writes the block itself" loop covers `doctor` and `meta`.
- [ ] **Step 2: Run** `bash tests/meta-skill.test.sh; bash tests/closing-block.test.sh` — Expected: FAIL.
- [ ] **Step 3: Implement** the skill text.
- [ ] **Step 4: Proof** `bash tests/meta-skill.test.sh && bash tests/closing-block.test.sh && bash tests/skills.test.sh` — `all cases passed` three times.
- [ ] **Step 5: Commit.**

### Task 10: documentation

**Files:** Modify `docs/skills.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `.sbx/README.md`, `tests/meta-skill.test.sh` (pins).

**Interfaces / what each page must say afterwards** (names only; wording follows the page):
- `docs/skills.md`, section `meta`: purpose (record, live table, host checkout); the 15-row snapshot table with `Pool role` and `Pool host`; the ⚠️ rule (not on `none` or `unknown:` values); the live table's rows and where each comes from; the three modes and the unchanged recovery hints; the sandbox wording; `--help`; `model: haiku` and that it never reads `handoff.md`. Add a Mermaid `flowchart` of the three modes (the diagram in this plan's header). Keep the phrases `Fact | Value | Likely stale`, `.codeo-sandbox` and the unreadable-record sentence that `tests/meta-skill.test.sh` pins; replace "thirteen rows".
- `docs/setting-up.md` host record paragraph and `.devcontainer/README.md` key list (line ~574): `pool_role` and `pool_name` and their values; `wifi` reads `none` on a wired Linux host (and `unknown: …` otherwise); `source=host` is printed live by `/codeo:meta` on a host checkout and never stored. In `.devcontainer/README.md`, find the capture diagram (the node containing `else none, or a VS Code placeholder`) and add the pool facts to it if it lists the facts; if it lists none, leave it.
- `.sbx/README.md` (line ~181): the record's keys now include the pool facts; `/codeo:meta` in a sandbox says "this sandbox".
- Run `grep -rn 'host_memory\|Likely stale\|thirteen' docs README.md .devcontainer/README.md .sbx/README.md` and update any other page that lists the record's keys or row count.

- [ ] **Step 1: Write the failing test:** in `tests/meta-skill.test.sh`, `grep -qF` checks that `docs/skills.md`'s meta section names `Pool role`, `This container, now` and `This sandbox, now` and `haiku`, that `.devcontainer/README.md` names `pool_role` and `pool_name`, that `docs/setting-up.md` names `pool_role`, and that none of the pages still says `thirteen rows`.
- [ ] **Step 2: Run** `bash tests/meta-skill.test.sh` — Expected: FAIL on those checks.
- [ ] **Step 3: Write the documentation** as above.
- [ ] **Step 4: Proof** `bash tests/meta-skill.test.sh && bash tests/links.test.sh && bash tests/readme.test.sh` — `all cases passed` three times.
- [ ] **Step 5: Commit.**

### Task 11: changelog and the whole gate

**Files:** Create `changelog.d/416.md`.

**Interfaces:** the fragment opens with `Config schema: unchanged`, `Shared state: unchanged` and `Safe to bump mid-workflow: yes` (the form of the other fragments; the host record gains keys but nothing reads them but `meta.sh`), a blank line, then one bullet per change ending `(#416).`: the pool keys and rows, the live table, the host checkout output, `--help`, `wifi=none` and the ⚠️ rule, the `haiku` skill, and the sandbox wording.

- [ ] **Step 1: Write the fragment.**
- [ ] **Step 2: Run the gate:** `bash tools/shellcheck.sh && bash scripts/containers.sh --check && bash tests/run.sh` — Expected: no ShellCheck output, `--check` exits 0, and the run ends with every file passing (it prints a failing file's output and exits non-zero otherwise).
- [ ] **Step 3: Check each acceptance criterion** against `init.md`'s list by running `bash scripts/meta.sh` here (this container: record or hint, live table with `Memory limit 4 GiB`, `Checkout issue #416 on feat/416-improve-codeo-meta-pool-role`), `bash scripts/meta.sh --help`, and `CODEO_DOCKERENV=/nonexistent CODEO_CONTAINERENV=/nonexistent CODEO_SANDBOX_MARK=/nonexistent bash scripts/meta.sh` (the host-checkout output).
- [ ] **Step 4: Commit.**
