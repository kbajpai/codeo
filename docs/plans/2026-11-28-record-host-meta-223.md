# Host record and /codeo:meta Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every codeo container, sbx sandbox and VS Code dev container records facts about its host once, and a new read-only skill `/codeo:meta` prints them with a note that the record is a snapshot.

**Architecture:** A new host script `codeo-host.sh` (beside `codeo-container.sh`, `codeo-sandbox.sh` and `codeo-track.sh`) captures the host's facts and prints a `key=value` record; both launchers pipe it into `$HOME/.codeo-host` inside the environment. The VS Code route runs nothing on the host, so `devcontainer-start.sh` writes a record whose host facts say why they are unknown. A plugin script `scripts/meta.sh` reads the record and prints it, and the skill `/codeo:meta` runs that script. Everything is bash 3.2-compatible on the host side and stubbed in tests, so no task needs the engineer's machine.

**Tech Stack:** bash (the host scripts under macOS bash 3.2), the `shell` suite (`bash tests/run.sh`), Markdown docs.

**Spec:** issue #223 and `.codeo/223/init.md` → Outcome (acceptance criteria verbatim). No separate reference doc: no architectural choice outlives this plan.

```mermaid
sequenceDiagram
    participant U as engineer
    participant L as launcher (codeo-container.sh / codeo-sandbox.sh)
    participant H as codeo-host.sh
    participant C as container or sandbox
    U->>L: codeo home / issue / shell
    L->>C: create (or find) the environment
    L->>C: test -s ~/.codeo-host
    alt no record yet
        L->>H: capture --name --image --source [--late]
        H-->>L: key=value lines (unknown: <why> for a fact it cannot get)
        L->>C: write ~/.codeo-host
    end
    U->>C: /codeo:meta
    C->>C: scripts/meta.sh reads ~/.codeo-host
    C-->>U: facts, capture time, snapshot note
```

## Global Constraints

- **Invariants:** none configured (`.invariants` is unset), so there is no invariants check to make.
- **The record** is the file `$HOME/.codeo-host` (override for tests: `CODEO_HOST_RECORD`), outside the clone and outside the `/workspaces` volume. It is never committed or pushed, never rewritten once it exists, and is written fresh by `--rebuild`.
- **Format:** lines `key=value`, one `#` comment line first. Keys, in this order: `captured` (UTC, `YYYY-MM-DDTHH:MM:SSZ`), `source` (`host-command`, `sandbox` or `dev-container`), `after_creation` (`yes`, only on a late capture), `container`, `image`, `host_name`, `host_user`, `host_os`, `host_arch`, `host_cpus`, `host_memory`, `engine`, `lan_ip`, `wifi`. A fact that cannot be supplied is `unknown: <one-line reason>`, never an empty value and never a missing key.
- **Public IP is never read:** `codeo-host.sh` calls no network service (no `curl`, `wget`, `dig`, `nslookup`), and no key holds a public address.
- **A failed capture never fails a creation.** A launcher that cannot run `codeo-host.sh` or cannot write the record prints one `note:` line and goes on, as it does for a missing `codeo-track.sh`.
- **Host scripts run under bash 3.2** (macOS): no associative arrays, no `${var,,}`, no `mapfile`.
- **Byte parity:** `.devcontainer/codeo`, `codeo-container.sh`, `codeo-host.sh` and `.sbx/codeo-sandbox.sh` equal their `templates/containers/` copies (`bash scripts/containers.sh --check`, run by `tests/containers.test.sh`), so each edit is made in both places.
- **`/codeo:meta` is unguarded** like `/codeo:doctor`: no role guard, no overlay, no lock, no inventory rule. `role.sh`, `lib/extension-points.tsv` and `docs/skills-inventory.md` do not change.
- **Calls made without asking** (answered by "go with your picks", flagged for review): the record holds no codeo version, and no architecture, CPU or memory the container itself sees, because those are the Docker VM's, not the host's. A Wi-Fi name that macOS hides reads `unknown: <reason>`.
- **Order:** every task is proved in this checkout by the `shell` suite; no task needs the shared environment (none is configured) or the engineer's host. The first acceptance criterion's real-Mac check belongs to `/codeo:qc`.
- **Documentation this change moves:** `README.md` (skills table, host command), `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md`, `docs/handoff.md` (default next goal), `docs/container-templates.md` (the managed files), and `changelog.d/223.md`. Task 8 owns them.

## Review Focus

- The capture is run with an empty `PATH` (no `uname`, `sw_vers`, `docker`): every fact reads `unknown: <reason>` and the script exits 0.
- A host name, user or Wi-Fi name containing spaces, `=`, quotes or `$(…)` is stored verbatim on one line and printed back unchanged, with no shell evaluation.
- `/codeo:meta` in an empty directory with no `.codeo/`, no lock and no git repository prints without error.
- A record with a missing key, or a truncated one, prints the keys it has and `unknown: not recorded` for the rest instead of failing.
- A second launcher run, or `--rebuild` of the launcher on a running container, never overwrites an existing record, and a stopped container is started before the record is tested.

## File Structure

| File | Responsibility |
|---|---|
| `.devcontainer/codeo-host.sh` (new) + `templates/containers/.devcontainer/codeo-host.sh` (new, same bytes) | `capture`: reads the host's facts, prints the record |
| `scripts/meta.sh` (new) | reads the record, prints facts + capture time + snapshot note |
| `skills/meta/SKILL.md` (new) | runs `meta.sh`, closing block |
| `.devcontainer/codeo-container.sh`, `.sbx/codeo-sandbox.sh` + templates | write the record at creation, late when missing |
| `.devcontainer/codeo` + template | download and update `codeo-host.sh` |
| `.devcontainer/scripts/devcontainer-start.sh` | writes the VS Code record when none exists |
| `tests/host.test.sh`, `tests/meta.test.sh`, `tests/meta-skill.test.sh`, `tests/host-launch.test.sh` (new); `tests/codeo-command.test.sh`, `tests/devcontainer.test.sh`, `tests/role-guard.test.sh` (changed) | proofs |

## Tasks

The proof of each task is the `shell` suite's `test` command, `bash tests/run.sh`, narrowed by the file-name pattern the task gives (the suite has no single-test `filter`; `run.sh <pattern>` runs the matching `tests/*.test.sh`). Task 9 runs the whole suite.

### Task 1: `codeo-host.sh capture`

**Files:**
- Create: `.devcontainer/codeo-host.sh` (mode 755), `templates/containers/.devcontainer/codeo-host.sh` (identical bytes; it names no project, so it holds no placeholder), `tests/host.test.sh`

**Interfaces:**
- Produces: `bash codeo-host.sh capture --name <container> --image <image> --source host-command|sandbox [--late] [--engine <text>]` prints the record (Global Constraints → Format) on stdout, exits 0 always; any other argument prints a usage line on stderr and exits 2. `--engine` replaces the Docker lookup (the sandbox launcher passes `sbx <version>`); without it, `engine` is `docker version --format {{.Server.Platform.Name}} {{.Server.Version}}`.
- Fact sources, tried in order, first non-empty wins (no network service in any):
  - `host_name`: macOS `scutil --get ComputerName`, else `hostname`.
  - `host_user`: `id -un`.
  - `host_os`: macOS `sw_vers -productName` + `-productVersion`; Linux `PRETTY_NAME` from `${CODEO_OS_RELEASE:-/etc/os-release}`; else `uname -sr`. Under WSL (`uname -r` contains `microsoft`) the text ends ` (WSL2, <WSL_DISTRO_NAME>)`.
  - `host_arch`: `uname -m`.
  - `host_cpus`: macOS `sysctl -n hw.ncpu`, else `nproc`.
  - `host_memory`: macOS `sysctl -n hw.memsize` (bytes → GiB), else `MemTotal` in `${CODEO_MEMINFO:-/proc/meminfo}`.
  - `lan_ip`: macOS `ipconfig getifaddr en0` then `en1`; else `hostname -I` first field, else `ip route get 1.1.1.1` (the `src` field, a local route lookup that sends nothing).
  - `wifi`: macOS `networksetup -getairportnetwork en0`, ignoring `You are not associated…`; else `iwgetid -r`; else `nmcli -t -f active,ssid dev wifi`. A Wi-Fi name macOS withholds reads `unknown: macOS hides the Wi-Fi name from command-line tools without Location Services permission`.
  - Every other miss reads `unknown: <command> not available` or `unknown: <command> printed nothing`.
- Values are single-line: newlines become spaces. Nothing is `eval`ed or `source`d.

- [ ] **Step 1: Write the failing test** `tests/host.test.sh`, in the style of `tests/codeo-command.test.sh` (stub `PATH` directory with `uname`, `sw_vers`, `scutil`, `sysctl`, `ipconfig`, `networksetup`, `id`, `hostname`, `nproc`, `docker`, `date`, and a logging `curl`/`wget`/`dig`/`nslookup`), cases:
  - `macos_record_has_every_key_in_order`: `uname -s`=Darwin; `captured` matches `^[0-9]{4}-…Z$`; `host_os=macOS 15.1`; `host_memory=16 GiB`; `source=host-command`; no `after_creation` line.
  - `linux_record_reads_os_release_and_meminfo` using `CODEO_OS_RELEASE` and `CODEO_MEMINFO` fixtures.
  - `late_capture_adds_after_creation_yes`.
  - `a_fact_the_host_cannot_supply_is_unknown_with_a_reason`: `networksetup` absent → `wifi=unknown: networksetup not available`; `ipconfig` printing nothing → `lan_ip=unknown: ipconfig printed nothing`.
  - `empty_path_gives_unknown_everywhere_and_exits_0`.
  - `values_with_spaces_equals_and_substitutions_are_kept_verbatim` (`hostname` prints `Kunal's Mac = $(touch pwned)`; no file `pwned` appears; the line round-trips).
  - `no_network_lookup_is_ever_run`: the logging `curl`, `wget`, `dig`, `nslookup` stubs were never called, and no value is the stub `ipify` address `203.0.113.9` the `curl` stub would print.
  - `bad_arguments_exit_2`.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh host`. Expected: FAIL (`codeo-host.sh` does not exist).
- [ ] **Step 3: Implement** `codeo-host.sh` with functions `fact <key> <cmd…>` (run, trim, single-line, or print the `unknown:` text), `is_macos`, `is_wsl`, `main` dispatching `capture`. Copy it byte for byte to the template path.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host`. Expected: PASS, including `containers` cases if the pattern matches (they run in Task 9).
- [ ] **Step 5: Commit** `feat(#223): capture the host's facts with codeo-host.sh`.

### Task 2: `scripts/meta.sh`, the display

**Files:**
- Create: `scripts/meta.sh` (mode 755), `tests/meta.test.sh`

**Interfaces:**
- Consumes: the record format of Task 1.
- Produces: `bash scripts/meta.sh [record-path]` (default `${CODEO_HOST_RECORD:-$HOME/.codeo-host}`) prints, always exit 0:
  - with a record: a heading line, one `label: value` line per key in the Task 1 order (labels: Captured, Created by, Container, Image, Host name, Host user, Host OS, Architecture, CPUs, Memory, Engine, LAN IP, Wi-Fi), `Captured after creation: yes — …` when `after_creation=yes`, then the snapshot note: `This is a snapshot taken when the container was created, not a live reading. Most likely stale: LAN IP, Wi-Fi, and the host OS version and engine after an update; the machine name and user rarely change.` A key absent from the file prints `unknown: not recorded`.
  - with no record, inside a container (`/.dockerenv` or `/run/.containerenv`, overridable by `CODEO_DOCKERENV`/`CODEO_CONTAINERENV`): `No host record: this container was created before codeo recorded its host. Run codeo home, codeo issue or codeo shell on the host to write one.`
  - with no record, outside a container: `No host record: this is not a container, so there is no record of a host. /codeo:meta reports the host of a codeo container or sandbox.`
- It needs no git repository, `.codeo/` or lock, and runs no command except `cat`-like reads.

- [ ] **Step 1: Write the failing test** `tests/meta.test.sh`, cases: `prints_every_fact_and_the_capture_time`, `unknown_fact_prints_its_reason`, `snapshot_note_names_lan_ip_and_wifi_as_stale`, `late_record_says_captured_after_creation`, `missing_key_prints_not_recorded`, `no_record_in_a_container_says_created_before`, `no_record_on_the_host_says_not_a_container`, `works_in_an_empty_directory_with_no_repo` (run from `mktemp -d`, `HOME` set to an empty dir), `value_is_printed_verbatim_not_evaluated`, `public_ip_never_appears` (fixture has none; assert no line matches `public`).
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh meta.test`. Expected: FAIL (script missing).
- [ ] **Step 3: Implement** `scripts/meta.sh`: read lines with `while IFS= read -r line` splitting at the first `=`, no `eval`.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh meta.test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(#223): show the host record with scripts/meta.sh`.

### Task 3: the `/codeo:meta` skill

**Files:**
- Create: `skills/meta/SKILL.md`, `tests/meta-skill.test.sh`
- Modify: `tests/role-guard.test.sh:15` (add `meta` to `unguarded=(doctor setup)`), `docs/skills.md` (a `## meta` section after `doctor`, with the four `###` parts, `Extension points` = `None.`, and the intro prose and flowchart naming it as standalone), `docs/handoff.md` (a default-next-goal row for `meta`: nothing; the engineer carries on), `README.md` (the skills table row and the prose that lists the lock-free skills)

**Interfaces:**
- Consumes: `scripts/meta.sh` (Task 2).
- Produces: frontmatter `name: meta`, a one-sentence `description` with triggers ("which machine is this", "host info", "meta", "where is this container running"), `model: sonnet`; first body line exactly `Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.`; body: run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/meta.sh"` from anywhere, report the output verbatim, then end with the closing block (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`) read with the Read tool, not a Bash command. No role guard, no `<!-- point -->` and no `<!-- rule -->` marker.

- [ ] **Step 1: Write the failing test** `tests/meta-skill.test.sh` (style of `tests/cleanup-skill.test.sh`): frontmatter name and model; the precedence line; the script reference; the closing-block cite; no `role-guard`, `point:` or `rule:` text; `docs/skills.md` has `## meta`; `docs/handoff.md` has a `meta` row.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh meta-skill`. Expected: FAIL.
- [ ] **Step 3: Write the skill and the doc entries** above.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh meta-skill && bash tests/run.sh skills && bash tests/run.sh closing-block && bash tests/run.sh role-guard && bash tests/run.sh readme`. Expected: all PASS (these are the suites that read every skill directory, `docs/skills.md`, the README and the guard list).
- [ ] **Step 5: Commit** `feat(#223): add the /codeo:meta skill`.

### Task 4: `codeo-container.sh` writes the record

**Files:**
- Modify: `.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-container.sh`
- Create: `tests/host-launch.test.sh` (container cases)

**Interfaces:**
- Consumes: `codeo-host.sh capture` (Task 1), found beside the launcher, or at `$CODEO_HOST` (override for tests).
- Produces: `ensure_record <name> <image> <created:0|1>` in `codeo-container.sh`, called from `bring_up` after `ensure_container` and before `run_start`. It runs `docker exec <name> bash -c 'test -s "$HOME/.codeo-host"'`; when that fails it runs the capture (`--source host-command`, plus `--late` when `created` is 0) and pipes it to `docker exec -i <name> bash -c 'umask 077; cat > "$HOME/.codeo-host"'`. A missing `codeo-host.sh` prints `codeo-container: note: codeo-host.sh is not beside this script, so no host record was written (codeo update fetches it)` once; any failure prints one `note:` line and returns 0. `cmd_shell` calls it too, after starting a stopped container. `ensure_container` records whether it created the container in a global read by `bring_up`.

- [ ] **Step 1: Write the failing test** `tests/host-launch.test.sh` with a `docker` stub that logs every call and answers `inspect`, `exec … test -s` (status from a file), `exec -i … cat >` (saves stdin to a file): `home_creation_writes_the_record_once` (stdin starts `# codeo host record`, has `source=host-command`, no `after_creation`); `second_run_does_not_rewrite`; `running_container_without_record_gets_a_late_one` (`after_creation=yes`); `shell_on_a_stopped_container_starts_it_then_records`; `missing_codeo_host_prints_one_note_and_still_creates`; `capture_failure_never_fails_the_launch`; `the_record_is_passed_through_stdin_not_on_the_command_line` (no host fact appears in the logged `docker` argv).
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh host-launch`. Expected: FAIL.
- [ ] **Step 3: Implement** `ensure_record`, wire it into `bring_up` and `cmd_shell`, and copy the edits to the template (placeholders stay as the template has them).
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host-launch && bash tests/run.sh cmd-mode && bash tests/run.sh containers`. Expected: PASS (the last two prove the existing launcher cases and the template parity still hold).
- [ ] **Step 5: Commit** `feat(#223): write the host record when the container is created`.

### Task 5: `codeo-sandbox.sh` writes the record

**Files:**
- Modify: `.sbx/codeo-sandbox.sh`, `templates/containers/.sbx/codeo-sandbox.sh`, `tests/host-launch.test.sh` (sandbox cases)

**Interfaces:**
- Produces: `ensure_record <name>` in `codeo-sandbox.sh`, called at the end of `ensure_sandbox` after the marker is written. It tests `"$sbx" exec "$name" bash -c 'test -s "$HOME/.codeo-host"'`; when missing it runs `codeo-host.sh capture --name <name> --image <create_agent or "sbx claude image"> --source sandbox --engine "sbx $("$sbx" version 2>/dev/null)"` (`--late` when the sandbox was not created in this run) and pipes it through `"$sbx" exec "$name" bash -c 'umask 077; cat > "$HOME/.codeo-host"'`. The same missing-script note and never-fails rule as Task 4, with the `codeo-sandbox:` prefix.

- [ ] **Step 1: Write the failing test**: in `tests/host-launch.test.sh`, with an `sbx` stub as `tests/sandbox.test.sh` has: `sandbox_creation_writes_the_record`, `existing_record_is_kept`, `late_record_for_an_existing_sandbox`, `engine_line_names_sbx`, `missing_script_notes_once`.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh host-launch`. Expected: FAIL on the sandbox cases.
- [ ] **Step 3: Implement** and mirror to the template.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh host-launch && bash tests/run.sh sandbox && bash tests/run.sh containers`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(#223): write the host record in an sbx sandbox`.

### Task 6: the `codeo` command fetches and updates `codeo-host.sh`

**Files:**
- Modify: `.devcontainer/codeo` (the `ensure_home` file list at line 124; the `cmd_update` list at line 790, its `chmod` at 807, its install sequence at 808-818 and the part-way messages), `templates/containers/.devcontainer/codeo`, `tests/codeo-command.test.sh`

**Interfaces:**
- Produces: `codeo-host.sh` is downloaded into `$CODEO_HOME` with the other scripts when missing, replaced by `codeo update` (the "failed part-way" messages name it among the old or new files), and its executable bit set.

- [ ] **Step 1: Write the failing test** in `tests/codeo-command.test.sh`: `first_use_downloads_codeo_host` (the `curl` stub log lists `.devcontainer/codeo-host.sh`); `update_installs_codeo_host` (and it appears in `installed codeo-host.sh`); `update_part_way_message_names_codeo_host`.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh codeo-command`. Expected: FAIL on the three new cases.
- [ ] **Step 3: Implement**, keeping the install order (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`, `codeo` last) and updating each part-way message.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh codeo-command && bash tests/run.sh containers`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(#223): codeo downloads and updates codeo-host.sh`.

### Task 7: the VS Code record

**Files:**
- Modify: `.devcontainer/scripts/devcontainer-start.sh` (a new step 3c after the window-title step at line 278), `tests/devcontainer.test.sh`

**Interfaces:**
- Produces: when `${CODEO_HOST_RECORD:-$HOME/.codeo-host}` does not exist, the start script writes it with `captured` (UTC now), `source=dev-container`, `container` (the clone folder name), `image=unknown: not known inside the container`, and every `host_*`, `engine`, `lan_ip` and `wifi` key as `unknown: VS Code started this container, and nothing of codeo's ran on the host`. An existing record (written by a launcher before this script ran) is never touched. A write that fails adds one TODO line and never changes the exit status. `devcontainer.json` and its test are unchanged.

- [ ] **Step 1: Write the failing test** in `tests/devcontainer.test.sh`: `start_writes_a_dev_container_record_when_none_exists`; `start_keeps_a_record_a_launcher_wrote`; `unwritable_record_path_is_one_todo_and_exit_0`; `devcontainer_json_still_has_no_localenv` (existing case stays green).
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh devcontainer`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement** step 3c (plain `printf` to a temp file, `mv` into place, `umask 077`).
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh devcontainer && bash tests/run.sh cmd-mode`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(#223): record what a VS Code container can say about its host`.

### Task 8: documentation and changelog

**Files:**
- Modify: `README.md` (the host command section: the `codeo-host.sh` file, the record, `/codeo:meta`), `.devcontainer/README.md` (the record under "Where these run" and the VS Code unknowns), `.sbx/README.md`, `docs/container-templates.md` (the managed `.devcontainer/codeo-host.sh` and the four host scripts), `docs/handoff.md` if Task 3 left a gap
- Create: `changelog.d/223.md` (bullets ending `(#223)`; no `Config schema:` line; `Shared state:` names `~/.codeo-host`; the `codeo update` needed for existing installs)

What each page must say afterwards: the record's path and keys; that it is written once at creation (and late by the launchers for an older container); that the public IP is never read; that VS Code containers show host facts as unknown and why; that `/codeo:meta` shows it and works anywhere; that `codeo update` fetches `codeo-host.sh`. The capture sequence is the Mermaid diagram above, placed in `.devcontainer/README.md`.

- [ ] **Step 1: Write the failing check**: `tests/readme.test.sh` and `tests/changelog.test.sh` already read these files; add to `tests/meta-skill.test.sh` the assertions `README.md` names `/codeo:meta` and `codeo-host.sh`, `.devcontainer/README.md` and `.sbx/README.md` name `.codeo-host`, `docs/container-templates.md` names `codeo-host.sh`, `changelog.d/223.md` exists and ends its bullets with `(#223)`.
- [ ] **Step 2: Run it to see it fail.** Run: `bash tests/run.sh meta-skill`. Expected: FAIL.
- [ ] **Step 3: Write the documentation** above.
- [ ] **Step 4: Run to see it pass.** Run: `bash tests/run.sh meta-skill && bash tests/run.sh readme && bash tests/run.sh changelog`. Expected: PASS.
- [ ] **Step 5: Commit** `docs(#223): document the host record and /codeo:meta`.

### Task 9: the whole suite

**Files:** none.

- [ ] **Step 1: Run** `bash tests/run.sh`. Expected: every file passes (this is the `shell` suite's `test` command; `build` is `true`).
- [ ] **Step 2: Run** `bash scripts/containers.sh --check`. Expected: exit 0, no differing file.
- [ ] **Step 3: Fix** any failure in the task that owns it, re-run, then stop. `/codeo:qc` checks the Mac-side criterion.

## Self-review

- **Coverage:** criterion 1 → Tasks 1, 2, 4, 6; criterion 2 → Tasks 5, 7 (sandbox full, VS Code unknown-with-reason); criterion 3 → Task 2's snapshot note; criterion 4 → Tasks 1 and 2's no-lookup and no-public-IP cases; criterion 5 → Task 2 (empty directory) and Task 3 (no guard); criterion 6 → every task's tests, the unknown fact in Tasks 1, 2 and 7.
- **Footprint:** see `plan.md` → Notes. The one exclusive resource is `skill:meta`.
