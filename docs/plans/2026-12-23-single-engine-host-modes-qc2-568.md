# Single-engine host modes: QC round 2 corrections Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** fix what `.codeo/568/qc.md` round 2 found: a host service stops guessing the engine, the docs say only true things, and the `agy` rough edges are closed.

**Architecture:** no new parts. `codeo-container.sh` loses its `PATH` guess, so with no `CODEO_HOST_MODE` it uses the engine saved beside it, else `claude`. `codeo` itself still auto-detects and passes the result on.

**Tech Stack:** bash (`codeo-container.sh` stays 3.2-clean), `awk`, `jq`, `agy` 1.6.2.

**Spec:** `docs/plans/2026-12-23-single-engine-host-modes-568.md`, and `.codeo/568/plan.md` Q6-Q8.

## What this replaces in the first plan

- *The engine does not travel over `home-launch.sh`: that machine uses its own `CODEO_HOST_MODE`, saved engine **or auto-detect***. Now: saved engine, else `claude`. The service gets no `CODEO_HOST_MODE` and runs on a narrowed `PATH`, so auto-detect there is wrong.
- Everything else in the first plan stands, its Global Constraints included.

## Global Constraints

- `codeo`'s own resolution is unchanged: `--engine` > `CODEO_HOST_MODE` > saved > auto-detect.
- `claude` mode behaves as before.
- Edit sources (`templates/containers/.devcontainer/*`, `.devcontainer/scripts/*`), then from the root: `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`. Never edit a rendered copy, `SHA256SUMS` or `CHANGELOG.md`.
- Tests never call a real `agy` or `claude`. Only Task 5 does, by hand, and it never passes `--dangerously-skip-permissions`, runs `/codeo:init`, or reads or copies a credential.
- Not in this plan (to be filed): the engine travelling with a service or pool request; a `claude` failure in `install.sh` / `codeo update` no longer stopping the `agy` half.

## Review Focus

1. An `agy`-only service host after this change, with no saved engine: it starts `claude` containers. Expected: the docs say to run `codeo engine agy` there once.
2. `codeo-container.sh` run directly from a clone on an `agy`-only machine: `claude` unless `CODEO_HOST_MODE` or the saved file says otherwise. Expected: its `--help` says so. (Task 1)
3. A claude-mode start: no re-run line appears in quiet output. (Task 2 test)
4. A container under `agy` with a newer plugin than the pin: still names `plugins.sh`, never "move the pin". (Task 3 test)
5. `codeo-probe` left installed after a failed probe run. Expected: the uninstall runs whatever the result. (Task 5)

---

### Task 1: a service host uses the saved engine only

**Files:** `templates/containers/.devcontainer/codeo-container.sh` (`sync_env_args`, its comment, the `CODEO_HOST_MODE` help text), `.devcontainer/README.md` (*Running on claude or agy*), `tests/cmd-mode.test.sh`.

- [ ] In `tests/cmd-mode.test.sh`, replace `t_agy_alone_on_path_is_detected` with `t_service_host_ignores_path`: with only an `agy` stub on `PATH` and no engine file or variable, `cm_run issue 5 fix/x` exits 0 and `cm_calls` holds no `CODEO_HOST_MODE`; with `echo agy >"$cm_dir/s/engine"` added, the start exec is `start_line 5 '-e CODEO_HOST_MODE=agy '`. The first half must fail.
- [ ] Delete the `command -v agy` line in `sync_env_args`.
- [ ] Comment and help text: unset or empty means the engine file beside the script, else `claude`.
- [ ] README, the *host service or pool host* paragraph: that machine uses the engine `codeo engine` saved there, else `claude`; it reads no `CODEO_HOST_MODE` of yours and does not look at `PATH`; an `agy` user runs `codeo engine agy` once on each.
- [ ] Regenerate (Global Constraints), commit.

**Proof:** `bash tests/run.sh cmd-mode` ends `all cases passed`.

### Task 2: the re-run line survives quiet output

**Files:** `templates/containers/.devcontainer/codeo-container.sh` (`cap_notices`), `templates/containers/.devcontainer/codeo` (`go_notices`), `tests/cmd-mode.test.sh`, `tests/codeo-command-go-done-serve.test.sh`.

- [ ] Tests, both failing first: a captured start log holding `devcontainer-start: to re-run this script: CODEO_HOST_MODE=agy bash .devcontainer/scripts/devcontainer-start.sh` shows that line, in quiet `codeo` container output (`t_quiet_shows_rerun_line`) and under `codeo go` (add the line to `t_go_quiet_shows_todo_lines_beneath_the_step_line`).
- [ ] Add `/^devcontainer-start: to re-run this script: /` to the pass rule of both awk programs, which stay identical. `devcontainer-start.sh` prints the line only under `agy`.
- [ ] Regenerate, commit.

**Proof:** `bash tests/run.sh cmd-mode codeo-command-go-done-serve` ends `all cases passed`.

### Task 3: `doctor` on a host does not advise a downgrade under `agy`

**Files:** `scripts/doctor.sh` (`plugin-pin`), `tests/agy-host-mode.test.sh`.

- [ ] Change the `doctor_agy_newer_than_pin_names_plugins_sh` block. On a host with `plugin.ref` `v1.5.0` (running 1.6.0 is newer) the row contains `move it forward` and `set plugin.ref to v1.6.0`, and lacks `install.sh`. With `v1.7.0` it keeps today's `install.sh ... --engine agy` assertions. Both container assertions are unchanged.
- [ ] In `doctor.sh`: in a container, keep the `agy` message; on a host, the *running is newer* branch and its message apply to both engines; only the older-than-pin command differs by engine.
- [ ] Commit.

**Proof:** `bash tests/run.sh agy-host-mode doctor` ends `all cases passed`.

### Task 4: true statements

**Files:** `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo` (`help go`), `docs/installing.md`, `docs/uninstalling.md`.

- [ ] `codeo.1` and `help go`, the permissions sentence: the run allows every command without asking; `sudo` stays on the ask list, which an unattended run cannot answer; the saved `command()` deny rules still refuse the command they name; the file-read deny rules do not stop a shell command, so a shell command there can read the container's `gh` token, as under `claude`.
- [ ] `docs/installing.md`, the `--scope project` sentence: with `agy` present and no `claude` it is the usage error `--scope project is for claude, and this run installs into agy only (agy has no project scope): pass --engine claude` (exit 2); with neither it is `--scope project needs claude (Claude Code), which is not installed`.
- [ ] `docs/uninstalling.md`, a short `agy` part: `agy plugin uninstall codeo`, `agy plugin uninstall superpowers`, and delete the saved engine `${CODEO_HOME:-~/codeo}/engine`; the `agy` plugin folder is shared by your containers.
- [ ] Regenerate, commit.

**Proof:** `bash scripts/containers.sh --check` prints only `ok` lines; `grep -rn 'do not stop a shell command\|still asks' templates/containers/.devcontainer` prints nothing; `bash tests/run.sh codeo-command` ends `all cases passed`.

### Task 5: does `agy` load an installed plugin unattended?

**Files:** `docs/plans/2026-12-23-agy-headless-init-568-findings.md` (a new dated section), `.devcontainer/README.md` (one sentence). Run by hand in this container, approved in Q8.

- [ ] Save `agy plugin list --json`. If it already names `codeo-probe`, stop.
- [ ] In a `mktemp -d` outside the repository, make `codeo-probe`: `plugin.json`; `skills/probe/SKILL.md` telling the model to run `echo PROBE-7Q4` and reply with its output; a root `hooks.json` in this repository's format whose `PreToolUse` hook on `run_command` writes a marker file at an absolute path in that folder.
- [ ] `agy plugin install <dir>`. In a second `mktemp -d` git repository run `agy --print "/codeo-probe:probe"` once, under `timeout 300`, with `--mode accept-edits` and `--settings` allowing only `command(echo)`, in the form the findings record.
- [ ] Whatever happened: `agy plugin uninstall codeo-probe`, remove both folders, and check the plugin list equals the saved one.
- [ ] Record the command, whether the skill expanded, whether the word came back and whether the marker was written. State in the README what was seen. If the installed skill did not load, stop and report: `codeo go` under `agy` depends on it, and that is a plan question.

**Proof:** the findings section exists with the three observations, and `agy plugin list --json` does not contain `codeo-probe`.

### Task 6: changelog and whole-branch gate

**Files:** `changelog.d/568.md`.

- [ ] Add one line each for the service-host engine change (with the `codeo engine agy` step), the re-run line and the `doctor` advice.
- [ ] Commit.

**Proof:** `bash tests/run.sh`, `bash tests/mac-check.sh`, `bash tools/shellcheck.sh` and `bash scripts/containers.sh --check` all pass.
