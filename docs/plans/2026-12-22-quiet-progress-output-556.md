# Quiet progress output for `codeo go`, `codeo issue` and `codeo home` Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A successful `codeo go <N>` prints only the `[1/7]`–`[7/7]` progress lines, any actionable `TODO` / `warning` lines and its three stdout lines. The raw Docker BuildKit layers, the container ID and the expected fallback plumbing go to a captured log that is shown (never swallowed) when a step fails and streamed live with `--verbose` or `CODEO_VERBOSE=1`. `codeo issue` and `codeo home` get the same quiet default and the same flag.

**Architecture:** Two layers, as the engineer decided (Q1).
1. **`codeo-container.sh` captures its own named commands** — `docker build` (both the image build and the private-context export), the two `git clone` execs, `docker run -d` and the `run_start` exec — by sending their **stderr** (through `redact_stream`, engineer requirement 1) to one temp log instead of to the terminal. Their stdout is untouched, so the container ID on a standalone `codeo issue` / `codeo home` stays (Q3). The script's own `building … / built … / note:` lines are left exactly as they are (Q1). At exit a single `EXIT` handler decides: exit 0 shows only the actionable lines of the log and deletes it; non-zero shows the log (whole when it has 60 lines or fewer, else its last 40 lines plus the kept file's path) and keeps the file only in the long case (engineer requirement 2).
2. **The launcher** parses `--verbose` on `go`, `issue` and `home` and exports `CODEO_VERBOSE=1` (so `go` → `issue` inherits it). `go_start_container` reads the `home-launch.sh` stream and the local `codeo issue` fallback line by line into a temp file, redacts each line, keeps the latest line as the spinner's label, and — without `--verbose` — prints nothing of it while the step runs. When step 7 settles it prints the actionable lines of that file beneath the step line; on failure it prints the file's tail first. With `--verbose` it streams as today.

The actionable set is an allow-list (Q2): `: TODO — ` lines, the `what is left to do, in this order:` block with its numbered lines, and `warning:` / `WARNING`. `--verbose` covers this machine only; a pool host keeps its own default (Q4).

**Tech Stack:** bash 4.3+ for the launcher (`.devcontainer/codeo`, rendered from `templates/containers/.devcontainer/codeo`); `codeo-container.sh` must stay **bash 3.2-clean** (`tests/mac-check.sh` runs `/bin/bash -n` on it): no `declare -A`, no array literals (indexed assignments), no `${v,,}`; the stubbed-host harness in `tests/fixtures/codeo-command-lib.sh` and the docker stub in `tests/host-launch.test.sh`.

**Spec:** issue #556 and `.codeo/556/plan.md` (Q1-Q6 answered). No reference doc: the change is output plumbing in two scripts.

```mermaid
flowchart TD
    subgraph launcher["launcher: codeo go N"]
        A[go_start_container] -->|kind container| B[home-launch.sh start]
        B -->|exit 0| Z[started on host]
        B -->|exit 3 or 127| C[local codeo issue fallback]
        B -->|other| F
        C -->|exit 0| Z
        C -->|non-zero| F[show capture tail,<br/>then go: container: reason, exit 1]
        B -. every line .-> L[temp file + spinner label]
        C -. every line .-> L
    end
    subgraph script["codeo-container.sh issue / home"]
        D[docker build, clone, docker run,<br/>run_start: stderr] -->|redact_stream| E[(temp log)]
        E -->|exit 0| G[actionable lines only]
        E -->|non-zero| H[whole log or last 40 + kept path]
    end
    C --> D
    Z --> N[actionable lines of the file<br/>beneath the step line]
```

## Global Constraints

- **Edit the template, then render.** Sources are `templates/containers/.devcontainer/codeo`, `codeo-container.sh` and `codeo.1`; `.devcontainer/<same>` are rendered copies and are what the tests run. After editing, from the repository root and in this order: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check` (CONTRIBUTING.md). Never edit a rendered copy or `templates/containers.manifest` by hand. `SHA256SUMS` is written only by the release; do not touch it.
- **stdout and exit codes are unchanged.** `codeo go` still prints exactly `<kind>: <name>`, `branch: <branch>`, `host: <host>`; standalone `codeo issue` / `codeo home` stdout (the `docker run -d` container ID, the `devcontainer-start:` say lines) is untouched (Q3); only stderr is captured in `codeo-container.sh`. `home-launch.sh` exit 3 (no service: fall back) and 127 (not in the home: fall back, with its existing `codeo: note: go: container: home-launch.sh is not in the home; starting on this machine` line) keep their meaning; every failure keeps its exit code and its `codeo: go: container: …` line.
- **Capture never swallows.** Failure shows the captured output on stderr before the non-zero exit. A log of 60 lines or fewer is printed whole and deleted; a longer one prints its **last 40 lines** and the line `codeo-container: the full output is kept in <path>` (launcher: `codeo: go: the full output is kept in <path>`), and that file is **not** removed by any exit handler (engineer requirement 2).
- **No credential reaches disk or the spinner label** (engineer requirement 1). In `codeo-container.sh` every captured line passes `redact_stream` before it is appended to the log. In the launcher every line passes `redact_line` (a bash form of the same `://user:pass@` → `://` rule) before it is written to the capture file or the label file.
- **Prompts stay answerable.** Only named commands are captured in `codeo-container.sh`, so `codeo-track.sh confirm`'s prompt is never captured there. Under `go` the fallback's whole stderr is read by the launcher, and that prompt (`Create another? [y/N] `, on stdout, no newline) would be held back by a line reader: the launcher reads with `read -t 1` and prints a partial line ending in `[y/N] ` immediately, after stopping the spinner (Task 4).
- **Allow-list, one definition.** The same `awk` program (below) selects the actionable lines in both scripts; a `# Keep in step with …` comment names the other copy, and Task 2 and Task 4 each test it.

  ```awk
  /what is left to do, in this order:/ { blk = 1; print; next }
  /: TODO — / || /warning:/ || /WARNING/ { print; next }
  blk && /^  [0-9]+\. / { print; next }
  { blk = 0 }
  ```
  Step 1 of Task 2 reads `.devcontainer/scripts/devcontainer-start.sh` (the report block near its end) and corrects the two literal strings above if the script spells them differently; the tests pin the corrected spelling.
- **Flag and variable.** `--verbose` only (`-v` is `--version`). `CODEO_VERBOSE` is on when set to anything but empty or `0`. `--verbose` is consumed by the launcher and never forwarded to `codeo-container.sh`, which reads `CODEO_VERBOSE` from its environment. `codeo list --verbose` is unchanged. `codeo update`'s output, `codeo list`'s columns, `codeo shell` and `codeo open` are untouched.
- **Progress rules from #523 hold.** Non-TTY stderr gets no ANSI escape and no carriage return and one announce line for step 7; `CODEO_PROGRESS=0` still prints no step line; `NO_COLOR` still means no escape codes in the spinner; INT and TERM still stop the spinner and exit 130 / 143.
- **Sandbox scope (my call, Review Focus).** `.sbx/codeo-sandbox.sh` is not changed: a standalone `codeo issue --sandbox` still streams raw, while `codeo go --sandbox` is quiet because the launcher's capture reads the fallback's whole stderr.
- **Pool hosts (Q4).** `--verbose` does not travel over the `home-launch.sh` ssh request; a pool host quiets by default and its failure output returns through ssh into the launcher's capture. `codeo-serve.sh` is not changed. Documented in Task 5.
- **The suite has no single-test filter** (`shell`: `bash tests/run.sh`). The narrow proof for a task is the named test file run directly; Task 6 runs the whole suite and the checks the issue names.
- **Documentation moved by this change** (Task 5): `.devcontainer/README.md` (command table, environment table, a "quiet output" paragraph), `docs/quickstart.md` (the `codeo go` walkthrough), `docs/troubleshooting.md` (a **new section appended at the end of the page**, so it merges as a clean append beside #554 and #555), `changelog.d/556.md`. The launcher help and `codeo.1` move in Task 1 (`tests/manpage.test.sh` pins help ↔ man). No wiki module is configured.
- **No invariants document, shared environment or `wiki` module is configured**, so there are no invariant checks, no `Needs lease:` tasks and no wiki pages. The lock's `host` is `container` and no task runs on the engineer's host: no task carries `Runs on:`.
- **Footprint check.** In flight: #554 (`qc`, sent back to `implement`; lists `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/gate.md`, `docs/configuration.md`, `scripts/doctor.sh`, `tests/doctor-3.test.sh`, `changelog.d/**`) — overlap on `docs/troubleshooting.md` only, answered *proceed and coordinate* (Q5): append a new section at the end of the page. #555 (`init`, no pushed footprint; the engineer reports edits to `templates/containers/.devcontainer/codeo`, `codeo.1`, `docs/troubleshooting.md`, `tests/codeo-command-go-done-serve.test.sh`, plus man-embed and re-stamp) — answered *proceed and coordinate* (Q6): whichever branch lands second rebases, re-runs the four render commands and takes the higher stamp; `templates/containers.manifest` is regenerated, never merged by hand. No `exclusive` resource is touched (`skills/**` is not).

## Review Focus

- **requirement 1:** is `redact_stream` / `redact_line` applied before *every* write to a log, a notice file or the label file — including the replayed `$held` export stderr (`redact_stream <"$held"`), which becomes a `cap_sink` call?
- **requirement 2:** no `rm` of the capture log on a non-zero exit with more than 60 lines, in either script; the single `EXIT` handler in `codeo-container.sh` is the only remover there, and `INT`/`TERM` reach it through `exit 130/143`.
- Existing assertions the engineer asked to keep valid: `building`, `built` and `note:` lines in `tests/cmd-mode.test.sh` / `tests/host-launch.test.sh`; `t_private_build_shows_the_held_stderr_of_a_good_export` still sees `WARNING: build progress line` because `WARNING` is on the allow-list.
- `t_go_streams_home_launch_progress_to_stderr` (`tests/codeo-command-go-done-serve.test.sh`) pins today's raw streaming; Task 4 rewrites it, and it must still prove the `home-launch: started on <host>` protocol line never appears on stderr.
- Scope call: sandbox start path unchanged (Global Constraints).
- The INT cleanup test uses TERM: the launcher installs the same `prog_spin_stop; exit …` handler for both, and a backgrounded test job cannot receive SIGINT (precedent: `tests/agy-spike-fixtures.test.sh`, `tests/cmd-mode.test.sh`).

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo-container.sh` | capture helpers, `EXIT` handler, six capture sites |
| `.devcontainer/codeo-container.sh` | rendered copy (by `--force`) |
| `templates/containers/.devcontainer/codeo` | `--verbose`, `verbose_on`, help text, spinner label file, `redact_line`, `go_start_container` capture, step 7 flow |
| `.devcontainer/codeo` | rendered copy |
| `templates/containers/.devcontainer/codeo.1`, `.devcontainer/codeo.1` | `--verbose` on `go` / `issue` / `home`, `CODEO_VERBOSE` |
| `templates/containers.manifest` | rewritten by `--stamp` |
| `tests/fixtures/codeo-command-lib.sh` | forward `CODEO_VERBOSE` in `cm_run`'s environment whitelist |
| `tests/codeo-command.test.sh` | flag and variable cases for `issue` and `home` |
| `tests/host-launch.test.sh` | `codeo-container.sh` capture cases (it already holds the docker stub) |
| `tests/codeo-command-go-done-serve.test.sh` | `go` capture, TTY, `NO_COLOR` and TERM cases; rewrite of `t_go_streams_home_launch_progress_to_stderr` |
| `.devcontainer/README.md`, `docs/quickstart.md`, `docs/troubleshooting.md` | documentation (Task 5) |
| `changelog.d/556.md` | fragment (Task 5) |

### Task 1: `--verbose` and `CODEO_VERBOSE` in the launcher, its help and the man page

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`cmd_go` ~4416, `cmd_issue` ~2313, `cmd_home` ~2092, the help blocks for `home` ~636, `issue` ~756, `go` ~1033 and the top-level ENVIRONMENT list ~537, `main`)
- Modify: `templates/containers/.devcontainer/codeo.1`
- Modify: `tests/fixtures/codeo-command-lib.sh` (~line 201, the `env -i` whitelist)
- Modify: `tests/codeo-command.test.sh`
- Render: the files `--stamp` / `--force` touch

**Interfaces:**
- Produces: `verbose_on()` — returns 0 when `CODEO_VERBOSE` is set to anything but empty or `0`; every command that takes `--verbose` runs `export CODEO_VERBOSE=1` while parsing it. Tasks 3 and 4 call `verbose_on`.

- [ ] **Step 1: Write the failing cases** in `tests/codeo-command.test.sh` (add to its `cases=( … )` array). Make the stub `codeo-container.sh` in `cm_setup` also record `${CODEO_VERBOSE-unset}` to `$cm_dir/verbose_seen` (the stub is in `tests/fixtures/codeo-command-lib.sh`; keep its existing `calls` line unchanged), and add `CODEO_VERBOSE` to the `env -i` whitelist beside `CODEO_PROGRESS` at ~line 201 using the same `${CODEO_VERBOSE+CODEO_VERBOSE=…}` form. Cases:
  - `t_issue_verbose_flag_sets_codeo_verbose_and_is_not_forwarded`: `codeo issue 5 feat/5-x --verbose` → `calls` holds `codeo-container.sh issue 5 feat/5-x pwd=…` with no `--verbose`, `verbose_seen` is `1`, exit 0; the same with `--verbose` first (`codeo issue 5 --verbose feat/5-x`).
  - `t_home_verbose_flag_in_either_order`: `codeo home --verbose`, `codeo home --verbose --rebuild`, `codeo home --rebuild --verbose` each exit 0, forward only `home` / `home --rebuild`, `verbose_seen` is `1`.
  - `t_codeo_verbose_env_is_inherited_and_zero_is_off`: `CODEO_VERBOSE=1 codeo issue 5 feat/5-x` → `verbose_seen` `1`; `CODEO_VERBOSE=0` → the script still receives it (`0`), and `verbose_on` treats it as off (asserted in Task 2's script test; here assert only the pass-through).
  - `t_verbose_is_rejected_where_it_does_not_apply`: `codeo shell home --verbose` and `codeo rm 5 --verbose` exit 2 with the usage line (unchanged behaviour: assert it so a later change does not add the flag by accident).
  - `t_help_lists_verbose`: `codeo go --help`, `codeo issue --help`, `codeo home --help` each contain `--verbose` in SYNOPSIS and OPTIONS, and each ENVIRONMENT list names `CODEO_VERBOSE`.
- [ ] **Step 2: Run to see them fail.** `bash scripts/containers.sh --force` is not needed yet (the tests run the rendered copy, which is still the old code). Run `bash tests/codeo-command.test.sh`. Expected: exit 1 with `FAIL` lines for the five new cases.
- [ ] **Step 3: Implement.**
  - Add near the progress helpers: `verbose_on() { [[ -n "${CODEO_VERBOSE:-}" && "${CODEO_VERBOSE}" != 0 ]]; }`.
  - `cmd_issue`'s option loop: add `--verbose) export CODEO_VERBOSE=1 ;;`. `cmd_go`'s loop: the same arm beside `--yes`. `cmd_home`: replace the `[[ $# -le 1 ]]` / `--rebuild`-only check with a loop accepting `--rebuild` and `--verbose` once each, any order, usage otherwise; it must still pass only `--rebuild` on to `codeo-container.sh home`.
  - Help: add `[--verbose]` to the three usage lines and SYNOPSIS blocks, an OPTIONS line `--verbose  stream the raw build and start output live instead of capturing it (on this machine; a pool host keeps its own default)`, and `CODEO_VERBOSE  1 (or any value but 0) does the same as --verbose and is inherited by codeo go's local codeo issue` to the ENVIRONMENT lists of those three commands and the top-level list (~537). Completions are generated from the help text (`comp_bash` ~1396, `comp_zsh` ~1483): no separate edit.
  - Man page: the same three option entries and one `.B CODEO_VERBOSE` entry beside `.B CODEO_PROGRESS` in `templates/containers/.devcontainer/codeo.1`; `tests/manpage.test.sh` requires every help flag and ENVIRONMENT variable to be in the page.
- [ ] **Step 4: Render.** `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check` — the last exits 0.
- [ ] **Step 5: Run to verify.** `bash tests/codeo-command.test.sh` → `all cases passed`; `bash tests/manpage.test.sh`, `bash tests/completion.test.sh`, `bash tests/codeo-help.test.sh`, `bash tests/man-embed.test.sh` → each exits 0.
- [ ] **Step 6: Commit** by name: the template `codeo`, `codeo.1`, the manifest, the rendered copies, `tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command.test.sh`. Subject `feat(cli): codeo go, issue and home take --verbose and CODEO_VERBOSE (#556)`.

**Proof of done (Task 1):** `bash tests/codeo-command.test.sh` prints `all cases passed` and exits 0 (the Step 2 run exited 1 with the five `FAIL` cases); `bash tests/manpage.test.sh` and `bash scripts/containers.sh --check` exit 0.

### Task 2: `codeo-container.sh` captures its own noisy commands

**Files:**
- Modify: `templates/containers/.devcontainer/codeo-container.sh` (near `redact_stream` ~449 and the `trap` lines ~299; `choose_context` export builds ~686-704; `ensure_container`'s two `docker build` lines ~897/899 and its `docker run -d` ~927; `ensure_clone` ~951 and ~960; `run_start` ~997; `cmd_home` ~1085 and `cmd_issue` ~1108)
- Modify: `tests/host-launch.test.sh`
- Render: `.devcontainer/codeo-container.sh`, `templates/containers.manifest`

**Interfaces:**
- Consumes: `CODEO_VERBOSE` in the environment (Task 1 exports it; a direct `bash codeo-container.sh issue …` reads it too).
- Produces, all in `codeo-container.sh`: `cap_init` (creates `$cap_file` with `mktemp "${TMPDIR:-/tmp}/codeo-container-log.XXXXXX"` unless verbose; leaves it empty when verbose or when `mktemp` fails), `cap_sink` (replaces `redact_stream >&2` at the capture sites: appends `redact_stream` output to `$cap_file`, or writes it to stderr when `$cap_file` is empty), `cap_notices <file>` (the allow-list `awk` program from Global Constraints), `cap_exit <status>` (the exit handler). Task 4 does not call them; it only parses their output.

- [ ] **Step 1: Read the exact report format.** Open `.devcontainer/scripts/devcontainer-start.sh` (the final "report" block, ~lines 548-563) and note the literal text of the TODO line, the `what is left to do, in this order:` line and a numbered line. If any differs from the `awk` program in Global Constraints, correct the program here and in Task 4 before going on.
- [ ] **Step 2: Write the failing cases** in `tests/host-launch.test.sh` (reuse its `pv_` docker/git stubs; extend the docker stub so that `build` also prints, to stderr, the lines `#6 CACHED`, `#7 CACHED`, `#8 exporting layers` and `fetch https://user:secret@example.test/r.git` when `$d/build_noise` exists, `exec … devcontainer-start.sh` prints `devcontainer-start: TODO — Claude Code is not logged in: run claude auth login`, `devcontainer-start: what is left to do, in this order:` and `  1. run claude auth login` to stderr and `devcontainer-start: ready` to stdout when `$d/start_todo` exists, and `build` / `clone` fail with a configurable number of noise lines when `$d/build_fail_lines=<n>` exists). Register each in the `cases=( … )` array:
  - `t_quiet_success_shows_only_actionable_lines`: a successful `issue` with `build_noise` and `start_todo` → stderr holds the TODO line, the `what is left to do` line and `  1. run claude auth login`, holds `codeo-container: building` (the script's own lines stay), and holds none of `#6 CACHED`, `#8 exporting layers`; stdout still holds what it held before the change (the stubbed container ID line and `devcontainer-start: ready`); no `codeo-container-log.*` file is left in `$TMPDIR`.
  - `t_quiet_success_shows_warning_lines`: the existing `export_warn` setup → stderr holds `WARNING: build progress line` (keeps `t_private_build_shows_the_held_stderr_of_a_good_export` valid).
  - `t_quiet_failure_prints_a_short_log_whole_and_removes_it`: `build_fail_lines=10` → exit status as before (assert the same non-zero value the pre-change test for a failed build asserts), stderr holds all ten noise lines and the first line of the header `codeo-container: output of the failed run:`; no log file is left.
  - `t_quiet_failure_keeps_a_long_log_and_names_it`: `build_fail_lines=100` → stderr holds the last 40 noise lines (the 61st-100th) and not the first 60, holds `codeo-container: the full output is kept in <path>`; the named file exists, has all 100 lines, and the run's exit status is the non-zero one (engineer requirement 2).
  - `t_quiet_log_never_holds_a_credential`: with `build_noise`, `fetch https://user:secret@example.test/r.git` appears nowhere in stderr and `secret` appears in no file under `$TMPDIR` after a failing run that kept its log (requirement 1).
  - `t_verbose_streams_everything_live`: `CODEO_VERBOSE=1` → stderr holds `#6 CACHED` and the other noise lines, and no log file is created; `CODEO_VERBOSE=0` behaves as quiet.
  - `t_quiet_interrupt_keeps_a_long_log`: start a build stub that prints 100 lines then sleeps; send TERM to the script; exit status 143, the log is kept and named (same rule through `exit 143`).
  - `t_standalone_stdout_is_untouched`: stdout of a successful `codeo-container.sh issue …` is byte-identical with and without `CODEO_VERBOSE=1`.
- [ ] **Step 3: Run to see them fail.** `bash tests/host-launch.test.sh` → exit 1, the new cases named in `FAIL` lines. (This test runs the script directly: no render needed first.)
- [ ] **Step 4: Implement** in the template, bash 3.2-clean:
  - Helpers beside `redact_stream` (the awk text is the Global Constraints block; the failure header, the 60/40 numbers and both strings are exact):

    ```bash
    cap_file=''
    # Quiet unless CODEO_VERBOSE is set to something other than empty or 0. Keep in step with verbose_on in codeo.
    cap_init() {
        [[ -z "${CODEO_VERBOSE:-}" || "${CODEO_VERBOSE}" == 0 ]] || return 0
        cap_file=$(mktemp "${TMPDIR:-/tmp}/codeo-container-log.XXXXXX" 2>/dev/null) || cap_file=''
    }
    cap_sink() {
        if [[ -n "$cap_file" ]]; then redact_stream >>"$cap_file"; else redact_stream >&2; fi
    }
    cap_notices() { awk '…' "$1"; }   # the allow-list; keep in step with go_notices in codeo
    cap_exit() {
        local rc=$1 n
        [[ -n "$cap_file" && -e "$cap_file" ]] || return 0
        if [[ "$rc" -eq 0 ]]; then
            cap_notices "$cap_file" >&2 || true
            rm -f "$cap_file"
            return 0
        fi
        n=$(wc -l <"$cap_file")
        echo 'codeo-container: output of the failed run:' >&2
        if [[ "$n" -le 60 ]]; then
            cat "$cap_file" >&2
            rm -f "$cap_file"
        else
            tail -n 40 "$cap_file" >&2
            echo "codeo-container: the full output is kept in $cap_file" >&2
        fi
    }
    ```
  - Replace the existing `trap cleanup_export EXIT` with `trap 'cap_rc=$?; cleanup_export; cap_exit "$cap_rc"' EXIT`; the `INT` / `TERM` traps stay (they `exit 130` / `exit 143`, which runs the `EXIT` trap with that status).
  - Capture sites — change only the sink and keep each command, its fd juggling and its error handling as they are: `redact_stream >&2` → `cap_sink` at the image `docker build` pair (~897/899), the private export `docker build` (~704 and the held replay `redact_stream <"$held" >&2` ~689/694 → `cap_sink <"$held"`; the held-replay form is `cap_sink <"$held" || true`), and the two clones (~951, ~960). Wrap `docker run -d …` in `{ docker run -d … 2>&1 1>&3 | cap_sink; } 3>&1` (stdout, the container ID, stays on stdout) and the `docker "$@"` in `run_start` the same way (so the container's `devcontainer-start.sh` stdout stays on stdout and its stderr — the TODO block — goes to the log). `set -o pipefail` is already on, so a failing `docker run` or start still fails the script.
  - Call `cap_init` in `cmd_home` and `cmd_issue`, after argument parsing and before `require_docker`. `shell`, `exec`, `open` and `sync` never call it, so nothing interactive is captured.
- [ ] **Step 5: Run to verify.** `bash tests/host-launch.test.sh` → `all cases passed`; `bash tests/cmd-mode.test.sh`, `bash tests/devcontainer.test.sh`, `bash tests/containers.test.sh`, `bash tests/gnu-free.test.sh`, `bash tests/shellcheck.test.sh` each exit 0 (a pre-existing assertion that expected raw build lines on stderr from a *successful* run, other than `building`/`built`/`note:`/`WARNING`, is updated to expect them only under `CODEO_VERBOSE=1`; say which in the commit body).
- [ ] **Step 6: Render and check.** `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check` (exit 0); `/bin/bash -n .devcontainer/codeo-container.sh` exits 0.
- [ ] **Step 7: Commit** by name: both `codeo-container.sh` copies, the manifest, `tests/host-launch.test.sh` and any test file Step 5 updated. Subject `feat(container): capture docker build, clone and start output unless --verbose (#556)`.

**Proof of done (Task 2):** `bash tests/host-launch.test.sh` prints `all cases passed` and exits 0 (the Step 3 run exited 1 with the eight new cases failing); `bash tests/cmd-mode.test.sh` and `bash scripts/containers.sh --check` exit 0.

### Task 3: A live spinner label, and the redaction helper, in the launcher

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`prog_spin_start` ~271, `prog_spin_stop`, a new `redact_line`)
- Modify: `tests/codeo-command-go-done-serve.test.sh`
- Render: `.devcontainer/codeo`, `templates/containers.manifest`

**Interfaces:**
- Produces: global `prog_label_file` (empty by default); when it names a readable file, the spinner appends ` — <first line of the file>` to its label on every tick. `prog_spin_start <label> [<elapsed-offset>]` starts the elapsed counter at the offset (default 0), so a restart can continue a step's elapsed time (`$((SECONDS - prog_step_t))`). `redact_line <text>` prints the text with every `://<userinfo>@` replaced by `://`. Task 4 uses all three.

- [ ] **Step 1: Write the failing cases** in `tests/codeo-command-go-done-serve.test.sh`. Copy the pty helper pattern from `tests/codeo-command-update.test.sh` (`cm_tty`, ~line 188: `script -qc "$cm_dir/ttyrun …" "$cm_dir/tty"`) into a `go_tty_run` helper in this file; each TTY case skips with a printed `skip:` line when `script` is missing, as that file does. Cases (add to the array):
  - `t_spinner_label_follows_the_label_file`: a small driver sources the template's helpers (the way `tests/codeo-command-update.test.sh` drives `prog_spin_start`), sets `prog_label_file` to a file holding `#12 [6/9] RUN npm ci`, runs `prog_spin_start "[7/7] container  starting container..."` for 3 seconds on a pty, rewrites the file to `#13 exporting layers` after 1 second; the transcript holds both labels and a `(2s)` or `(3s)` elapsed counter.
  - `t_spinner_restart_keeps_elapsed`: `prog_spin_start label 7` → the transcript's first counter is `(7s)` or `(8s)`.
  - `t_spinner_label_no_color_has_no_escapes`: with `NO_COLOR=1` the transcript holds the label and no `\033`.
  - `t_redact_line_strips_userinfo`: `redact_line 'fetch https://user:secret@example.test/r.git ok'` prints `fetch https://example.test/r.git ok`; a line with no `://…@` is unchanged; two URLs in one line are both stripped.
  - `t_spinner_stops_on_term_and_removes_nothing_it_does_not_own`: the driver holding a running spinner receives TERM → exit status 143, the transcript's last line is clear of spinner text, and a file named by `prog_label_file` still exists (the owner removes it, Task 4).
- [ ] **Step 2: Run to see them fail.** `bash tests/codeo-command-go-done-serve.test.sh` → exit 1 naming the five cases (the file runs the rendered copy, still the old code).
- [ ] **Step 3: Implement.** In `prog_spin_start`: take `${2:-0}` as the initial `elapsed`; in the subshell's loop, before each `printf`, `cur=''; if [[ -n "$pf" && -r "$pf" ]]; then IFS= read -r cur <"$pf" || true; fi` (with `pf` copied from `$prog_label_file` before forking) and print `"$label${cur:+ — ${cur//[[:cntrl:]]/}}"` truncated to 72 columns minus the counter. Both the colour and the `NO_COLOR` branches keep their current escape rules. Add `redact_line() { local t=$1; while [[ "$t" =~ ://[^/@[:space:]]*@ ]]; do t=${t/"${BASH_REMATCH[0]}"/://}; done; printf '%s\n' "$t"; }`.
- [ ] **Step 4: Render.** `bash scripts/containers.sh --stamp`, `--force`, `--check` (exit 0).
- [ ] **Step 5: Run to verify.** `bash tests/codeo-command-go-done-serve.test.sh` → `all cases passed`; `bash tests/codeo-command-update.test.sh` still exits 0 (it shares the spinner).
- [ ] **Step 6: Commit** by name: the template, the rendered copy, the manifest, the test. Subject `feat(cli): the progress spinner can show the latest output line (#556)`.

**Proof of done (Task 3):** `bash tests/codeo-command-go-done-serve.test.sh` prints `all cases passed` and exits 0 (the Step 2 run exited 1 with the five cases failing); `bash tests/codeo-command-update.test.sh` exits 0.

### Task 4: `codeo go` captures step 7

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (`go_start_container` ~4355, `cmd_go` step 7 ~4563, its traps ~4430)
- Modify: `tests/codeo-command-go-done-serve.test.sh`
- Render: `.devcontainer/codeo`, `templates/containers.manifest`

**Interfaces:**
- Consumes: `verbose_on`, `prog_label_file`, `prog_spin_start <label> <offset>`, `redact_line` (Tasks 1 and 3).
- Produces: `go_notices <file>` (the allow-list `awk`; keep in step with `cap_notices`), `go_capture_loop <file>` (reads stdin as lines, applies `redact_line`, appends to `<file>`, writes the line's first 48 characters to `$prog_label_file`; in verbose mode also prints the line to stderr, except the `home-launch: started on ` protocol line), `go_capture_tail <file>` (prints the file whole when it has 60 lines or fewer, else its last 40 lines and `codeo: go: the full output is kept in <file>`; returns 1 when it kept the file).

- [ ] **Step 1: Rewrite and add the failing cases** in `tests/codeo-command-go-done-serve.test.sh` using `go_setup` / `go_container_setup` and the `hl_err` / `hl_rc` stub files (extend the `home-launch.sh` stub so an `hl_out` file is also printed to **stdout** before the `started on` line is not needed: `hl_err` carries the noise). Registered in the array:
  - `t_go_streams_home_launch_progress_to_stderr` is **renamed** `t_go_verbose_streams_home_launch_progress_to_stderr` and runs `codeo go 5 --verbose`; its assertions (both stub lines on stderr, the `started on` line absent, stdout clean) stay.
  - `t_go_quiet_hides_home_launch_noise`: `hl_err` holds `#6 CACHED`, `#7 CACHED`, `sha256:0123…`, `home-launch: no host service configured`, a 64-hex container ID; run `codeo go 5`, non-TTY → stderr holds `[1/7] home` … `[7/7] container  started …` and none of the five noise lines; stdout is exactly the three lines.
  - `t_go_quiet_shows_todo_lines_beneath_the_step_line`: `hl_err` also holds the `devcontainer-start: TODO — …`, `devcontainer-start: what is left to do, in this order:`, `  1. run claude auth login` and `warning: x` lines, plus an unrelated `  2. noise` line after a blank line → stderr holds the four actionable lines after the `[7/7] container  started` line, in that order, and not `  2. noise`.
  - `t_go_quiet_fallback_hides_plumbing`: `hl_rc` 3; the local `codeo issue` stub (the stub `codeo-container.sh` in `cm_home`) prints `no pool host holds #5`, `codeo-container: building …` and `docker-desktop://…` on stderr and one `devcontainer-start: TODO — x` → only the TODO line shows; the exit is 0.
  - `t_go_quiet_failure_shows_the_capture`: `hl_rc` 1 with `hl_err` of 12 lines ending `home-launch: boom` → exit 1, stderr holds all twelve lines **before** `codeo: go: container: home-launch: boom; the branch is pushed: retry with codeo issue 5 feat/5-x` (byte-identical to today's line); with 100 lines → the last 40, the line `codeo: go: the full output is kept in <path>`, the path exists.
  - `t_go_quiet_fallback_failure_keeps_the_exit_code`: the fallback exits 7 → `go` exit code and `codeo: go: container: codeo issue … failed; the branch is pushed: retry with codeo issue …` line unchanged, capture shown before it.
  - `t_go_codeo_verbose_env_streams`: `CODEO_VERBOSE=1 codeo go 5` behaves as `--verbose`; `CODEO_VERBOSE=0` as quiet; `codeo go 5 --verbose` makes the fallback `codeo issue` see `CODEO_VERBOSE=1` (the stub records it).
  - `t_go_quiet_redacts_before_writing`: `hl_err` holds `fetch https://user:secret@example.test/r.git`; after a failing run with 100 lines (file kept) the kept file does not contain `secret`.
  - `t_go_quiet_prompt_is_not_held_back`: the fallback stub prints `Create another? [y/N] ` with no newline then reads one line from stdin; run on a pty with `y` typed → the prompt text appears in the transcript before the answer and the run exits 0.
  - `t_go_tty_quiet_spinner_shows_live_activity`: on a pty, `home-launch.sh` stub prints `#6 CACHED` then sleeps 2 s then prints `#7 exporting` then 1 s more → the transcript holds a spinner frame whose label includes `#6 CACHED` and an elapsed counter of at least `(1s)`, later one with `#7 exporting`, and the settled `[7/7] container` line; no raw noise line appears as its own line.
  - `t_go_non_tty_announces_step_7_once`: non-TTY → exactly one `  [7/7] container  starting container...` line, no `\r`, no `\033`; `CODEO_PROGRESS=0` prints no step line and still hides the noise.
  - `t_go_term_stops_spinner_and_removes_label_file`: TERM during step 7 on a pty → exit 143, no `codeo-go-label.*` file left in `$TMPDIR`.
- [ ] **Step 2: Run to see them fail.** `bash tests/codeo-command-go-done-serve.test.sh` → exit 1, naming the new and renamed cases.
- [ ] **Step 3: Implement** in the template:
  - `go_notices`: the Global Constraints `awk` program over a file.
  - `go_start_container`: replace the live `while read … printf >&2` loop and the `| tee "$errf" >&2` by `go_capture_loop "$errf"` fed the same pipelines (`{ … >&2; } 2>&1 | go_capture_loop "$errf"`), keeping `|| rc=${PIPESTATUS[0]}`. The loop reads with `IFS= read -r -t 1 l`: status 0 is a full line; a status above 128 with a non-empty `l` is a partial line — when it ends in `[y/N] ` call `prog_spin_stop`, print it to stderr unredacted-free (it is a fixed prompt, but pass it through `redact_line` anyway), then go on; any other partial is held until its newline; EOF with a non-empty `l` is handled as a last line. Each full line: `l=$(redact_line "$l")`, append to the file, write `${l:0:48}` to `$prog_label_file` (`printf '%s\n' … >"$prog_label_file"`), and in verbose mode print it to stderr unless it starts `home-launch: started on `.
  - The failure paths (`rc` not 0/3/127; the fallback's non-zero) call `go_capture_tail "$errf"` after computing `reason` and before `go_fail`, and remove `errf` only when it returns 0.
  - The 127 note (`codeo: note: go: container: home-launch.sh is not in the home; …`) is printed through a `go_note` helper that does `prog_spin_stop`, prints, then `prog_spin_start "$go_step_tag  starting $kind..." $((SECONDS - prog_step_t))` when a spinner was running.
  - `cmd_go` step 7: `prog_label_file=$(mktemp "${TMPDIR:-/tmp}/codeo-go-label.XXXXXX")` when not verbose and `prog_is_tty`; `prog_step_start "$go_step_tag" "starting $kind..." 1` when not verbose (the verbose branch keeps today's `printf '  %s  starting %s...\n'`, guarded by `CODEO_PROGRESS != 0`); after `prog_step_done`, `go_notices "$go_cap_file" >&2` (non-verbose only) and remove the label file. Add the label file's removal to the `EXIT`, `INT` and `TERM` traps of `cmd_go` (the existing `prog_spin_stop` stays first). `go_cap_file` is the `errf` of the path that ran last (set by `go_start_container`; deleted after the notices are printed).
- [ ] **Step 4: Render.** `bash scripts/containers.sh --stamp`, `--force`, `--check` (exit 0).
- [ ] **Step 5: Run to verify.** `bash tests/codeo-command-go-done-serve.test.sh` → `all cases passed`; `bash tests/codeo-command.test.sh`, `bash tests/home-launch.test.sh`, `bash tests/host-launch.test.sh` exit 0.
- [ ] **Step 6: Commit** by name: the template, the rendered copy, the manifest, the test. Subject `feat(cli): codeo go keeps the container step quiet unless --verbose (#556)`.

**Proof of done (Task 4):** `bash tests/codeo-command-go-done-serve.test.sh` prints `all cases passed` and exits 0 (the Step 2 run exited 1 with the new and renamed cases failing); `bash tests/home-launch.test.sh` and `bash scripts/containers.sh --check` exit 0.

### Task 5: Documentation and the changelog fragment

**Files:**
- Modify: `.devcontainer/README.md` (command table rows ~273-279 and ~271; the environment table ~357; the `codeo go` description ~367-399)
- Modify: `docs/quickstart.md` (the `codeo go <N>` walkthrough ~118-132)
- Modify: `docs/troubleshooting.md` (**append a section at the end of the file**; no existing line is edited)
- Create: `changelog.d/556.md`

**Interfaces:**
- Consumes: the exact strings from Tasks 2 and 4 (`codeo-container: output of the failed run:`, `codeo-container: the full output is kept in <path>`, `codeo: go: the full output is kept in <path>`).
- Produces: nothing a later task reads.

- [ ] **Step 1: `.devcontainer/README.md`.** Add `[--verbose]` to the `codeo go`, `codeo issue` and `codeo home` rows; add a `CODEO_VERBOSE` row to the environment table (`1` or any value but `0`: stream the raw build and start output live; inherited by `codeo go`'s `codeo issue`; same as `--verbose`); add one paragraph after the `codeo go` description: by default `go`, `issue` and `home` print compact progress, show `TODO` and `warning` lines, and keep Docker's build output in a temporary log that is printed when a step fails (the last 40 lines and the log's path when it is long); `--verbose` shows it live; **`--verbose` covers this machine only — a pool host keeps its own default, and its failure output comes back through ssh**. A flow stays prose: no diagram on this page changes.
- [ ] **Step 2: `docs/quickstart.md`.** In the `codeo go <N>` walkthrough show the compact output (the seven `[n/7]` lines and a `TODO` line beneath `[7/7]`) and one sentence naming `--verbose`.
- [ ] **Step 3: `docs/troubleshooting.md`.** Append at the end a new top-level entry in the page's own symptom / cause / fix form, titled "`codeo go`, `codeo issue` or `codeo home` printed no build output": symptom (a start shows only progress lines and any `TODO`), cause (the build and start output is captured by default), fix (re-run with `--verbose` or `CODEO_VERBOSE=1`; on failure the captured output is printed, and when it is long its last 40 lines and `the full output is kept in <path>`; the pool-host caveat). Edit nothing else on the page.
- [ ] **Step 4: `changelog.d/556.md`** exactly:

  ```markdown
  Config schema: 1 (unchanged)
  Shared state: none
  Safe to bump mid-workflow: yes

  - `codeo go`, `codeo issue` and `codeo home` keep Docker build, clone and start output in a temporary log by default and print only the compact progress lines, `TODO` and `warning` lines; the captured output is printed when a step fails, and `--verbose` or `CODEO_VERBOSE=1` streams it live as before (#556).
  ```
- [ ] **Step 5: Verify.** `bash tools/changelog.sh cat` exits 0 and prints the `(#556)` bullet; `bash tests/run.sh env-docs manpage changelog quickstart readme docs` exits 0.
- [ ] **Step 6: Commit** the four files by name: `docs: quiet progress output, --verbose and the changelog fragment (#556)`.

**Proof of done (Task 5):** `bash tools/changelog.sh cat` exits 0 and prints the `(#556)` bullet; `bash tests/run.sh env-docs manpage changelog quickstart readme docs` exits 0.

### Task 6: The whole gate

**Files:** none changed (a failure here is fixed in the task that owns the file, then this task is run again).

**Interfaces:**
- Consumes: Tasks 1-5, committed.
- Produces: the evidence for the issue's last acceptance criterion.

- [ ] **Step 1:** `bash scripts/containers.sh --check` — exit 0.
- [ ] **Step 2:** `bash tools/shellcheck.sh` — exit 0, no findings.
- [ ] **Step 3:** `bash tests/mac-check.sh` — exit 0 (it runs `/bin/bash -n` on `codeo-container.sh`).
- [ ] **Step 4:** `bash tests/run.sh` — exit 0.

**Proof of done (Task 6):** all four commands above exit 0, run in that order from the repository root on the committed tree (`git status --short` prints nothing).
