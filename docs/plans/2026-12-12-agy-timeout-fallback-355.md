# Use `timeout`, then `gtimeout`, then no bound for agy's sign-in probe, review run and doctor check — Implementation Plan (#355)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `review.sh status` reports the real sign-in (`yes` or `no`) on a machine with no `timeout`, and `review.sh status`, `review.sh run` and `doctor.sh`'s `agy` check bound agy with `gtimeout` when that is the only timeout binary.

**Architecture:** Today `status` runs `timeout 20 agy usage` unguarded (`scripts/review.sh:147`), so a missing `timeout` gives exit 127 and `sign-in=unknown`; `run` (`scripts/review.sh:641`) and `doctor.sh` (`scripts/doctor.sh:791`) guard with `command -v timeout` and lose their bound when only Homebrew's `gtimeout` exists. One function, `codeo_timeout_bin` in `lib/env.sh` (both scripts already source it), becomes the only place that picks the binary: `timeout`, else `gtimeout`, else nothing. Each of the three call sites builds its bound from that answer and runs unbounded when it is empty.

```mermaid
flowchart TD
    A[codeo_timeout_bin] --> B{timeout on PATH?}
    B -- yes --> T[prints timeout]
    B -- no --> C{gtimeout on PATH?}
    C -- yes --> G[prints gtimeout]
    C -- no --> N[prints nothing]
    T --> S
    G --> S
    N --> S
    S["status: [bin -k 5 20] agy usage<br/>run: [bin -k 5 timeout+grace] agy …<br/>doctor: [bin 40] review.sh status"]
    S --> R{probe exit}
    R -- 0 --> Y[sign-in=yes]
    R -- "124, 137, 126, 127" --> U[sign-in=unknown]
    R -- other --> X[sign-in=no]
```

**Tech Stack:** Bash, the repository's `shell` suite (`tests/env.test.sh`, `tests/review.test.sh`, `tests/doctor.test.sh`, `tests/review-docs.test.sh`, the stub `tests/fixtures/agy/stub-agy.sh`), `shellcheck`.

**Spec:** none — a small fix; the issue's Key Requirements fix the behaviour and the reasoning is in this header and `.codeo/355/plan.md`. The standing reference, `docs/review-engine.md`, is updated by Task 4.

**Decisions.** The lookup is one shared function in `lib/env.sh`, so the three call sites cannot drift. `status` passes `-k 5` (the issue's requirement), so a probe that ignores TERM is killed and exits 137; 137 therefore joins 124, 126 and 127 as `unknown`. With no binary the probe runs unbounded, as `run` already does (the issue's requirement). Rejected: a copy of the two-line lookup in each script (two lists to keep equal, the reason #357 gave for `agy_env_strip`); a bash watchdog (background `sleep` and `kill`) as a third fallback (the issue asks for unbounded, and it is more code to get right than the bug is worth); moving the other `command -v timeout` sites (`doctor.sh:111` and `:816`, `wiki.sh`, `live.sh`, `hooks/live-signal.sh`, `.devcontainer/`) to the helper (not in the issue; they already degrade correctly and can adopt it later).

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **The order, exactly:** `timeout` when it is on `PATH`, else `gtimeout`, else no bound. `timeout` wins when both exist.
- **The bounds, exactly:** `status`: `<bin> -k 5 20`. `run`: `<bin> -k 5 <review.agy.timeout + grace>` (unchanged but for the binary). `doctor.sh`'s `agy` check: `<bin> 40` (unchanged but for the binary).
- **`status` keeps its contract:** always exit 0, the same four lines, the probe still `usage` with the stripped environment of #357. `sign-in=unknown` for exit 124, 137, 126, 127 and for a command that is not installed; `yes` for 0; `no` for anything else.
- **`run` keeps its contract:** same exit codes, manifest and stdout; with `timeout` on `PATH` its command line is byte-for-byte what it is today.
- **`doctor.sh`:** only the `agy` check changes (lines 789-792). The `plugin-allow` and `wiki` checks keep their own `command -v timeout` guards. The `agy` row is still always `ok`.
- **Out of scope** (from the issue): #357's environment strip and `--disable-slash-commands`, the `brain/` race and `conversations/*.db` (#342), the `claude-model` check. Also not changed: the other `timeout` call sites named under Decisions.
- **Tests never need a real timeout binary.** Every new case hides `timeout` and `gtimeout` with `path_without` and, where it wants one, puts the fixture `tests/fixtures/stub-timeout.sh` on `PATH` under the name it needs, so the cases give the same result on Linux, stock macOS and macOS with coreutils.
- **Suite stays green on every commit:** a failing test is committed together with the code that makes it pass.
- **Environment.** No shared environment is configured, so no task needs a lease and every task is proved in this checkout. No task runs on the engineer's host. There is no wiki module: no wiki page changes.
- **Documentation moved by the change** (Task 4): `docs/review-engine.md` (the introduction, Settings, and the Limits bullet "A signed-out agy waits"), `docs/troubleshooting.md` (the `agy` doctor row) and the changelog fragment `changelog.d/355.md`.
- **Proof of done** for every task is a command of the `shell` suite. The suite has no `filter`; its `test` command is `bash tests/run.sh`, whose optional pattern argument runs only the test files whose name contains it. The full `bash tests/run.sh` and `shellcheck` close Task 4.

## Review Focus

Inputs the criteria imply but do not spell out; each has its assertion in the task named.

- **Both binaries on `PATH`:** `timeout` is used and `gtimeout` is never called (Task 1 and Task 2).
- **A probe killed after ignoring TERM** exits 137 under `-k 5`; that is `unknown`, not `no` (Task 2).
- **No binary and an agy that cannot run** (exit 127 from the command itself): still `unknown`, so "could not run" keeps its meaning (Task 2).
- **`set -e` and an empty answer:** `codeo_timeout_bin` exits 0 when it prints nothing, so `bin=$(codeo_timeout_bin)` never ends a `set -euo pipefail` script, and an empty bound array expands safely on bash 3.2 (`${bound[@]+"${bound[@]}"}`) (Task 1, Task 2).
- **The existing no-`timeout` cases on a Mac with coreutils:** `run_works_without_timeout_and_never_calls_it_not_installed` and `doctor_agy_without_timeout_still_reports_installed` hide only `timeout` today, so there they would silently test the `gtimeout` path; both now hide `gtimeout` too (Task 2, Task 3).

## File Structure

| Path | Change |
|---|---|
| `lib/env.sh` | `codeo_timeout_bin`, and its line in the header's Functions list |
| `tests/fixtures/stub-timeout.sh` | new: a stand-in for `timeout`/`gtimeout` that logs its call and runs the command |
| `tests/env.test.sh` | one new case |
| `scripts/review.sh` | `status` and `run` build their bound from `codeo_timeout_bin`; `status` reads 137 as unknown; comments |
| `tests/review.test.sh` | four new cases; one existing case hides `gtimeout` too |
| `scripts/doctor.sh` | the `agy` check's outer bound; the stale comment |
| `tests/doctor.test.sh` | one new case; one existing case tightened |
| `tests/review-docs.test.sh` | pins the new wording |
| `docs/review-engine.md`, `docs/troubleshooting.md` | which binaries bound agy, and what `unknown` means now |
| `changelog.d/355.md` | the changelog fragment |

---

### Task 1: `codeo_timeout_bin` and the timeout stub

Runs in this checkout. Files: `tests/fixtures/stub-timeout.sh` (new), `tests/env.test.sh`, `lib/env.sh`.

**Interfaces.** Produces:
- `codeo_timeout_bin` in `lib/env.sh`: no arguments; prints `timeout` when `command -v timeout` succeeds, else `gtimeout` when `command -v gtimeout` succeeds, else nothing; always returns 0.
- `tests/fixtures/stub-timeout.sh`, used by Tasks 2 and 3 through a symlink named `timeout` or `gtimeout`:

```bash
#!/usr/bin/env bash
# A stand-in for timeout or gtimeout, named by the symlink it is called through. Never bounds anything.
#
#   TIMEOUT_STUB_LOG   a file that gets one line per call: the name it was called as, then its arguments
#   TIMEOUT_STUB_EXIT  when set, exit with that code without running the command (124 replays a timeout, 137 a kill)
#
# Otherwise it drops a leading `-k <n>` and the duration and runs the rest, with that command's exit status.
set -uo pipefail
[[ -z "${TIMEOUT_STUB_LOG:-}" ]] || printf '%s %s\n' "${0##*/}" "$*" >> "$TIMEOUT_STUB_LOG"
[[ -z "${TIMEOUT_STUB_EXIT:-}" ]] || exit "$TIMEOUT_STUB_EXIT"
[[ "${1:-}" != -k ]] || shift 2
shift
exec "$@"
```

  Make it executable (`chmod +x`), as `stub-agy.sh` is.

- [ ] **Step 1: The stub.** Create `tests/fixtures/stub-timeout.sh` as above.

- [ ] **Step 2: Write the failing case** in `tests/env.test.sh` and add its name to the `for c in …` line. It sources `tests/fixtures/path-without.sh` if the file does not already.

```bash
timeout_bin_prefers_timeout_then_gtimeout() {
    local dir none bin out
    dir=$(mktemp -d)
    none=$(path_without "$dir/none" timeout gtimeout)
    mkdir "$dir/g" "$dir/both"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$dir/g/gtimeout"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$dir/both/gtimeout"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$dir/both/timeout"
    for bin in "both timeout" "g gtimeout" "none-only "; do
        out=$(PATH="$dir/${bin%% *}:$none" bash -c "set -euo pipefail; source '$plugin_root/lib/env.sh'; b=\$(codeo_timeout_bin); echo \"[\$b]\"") || fail "codeo_timeout_bin failed under set -e for ${bin%% *}"
        [[ "$out" == "[${bin#* }]" ]] || fail "${bin%% *}: want [${bin#* }] got $out"
    done
    rm -rf "$dir"
}
```

  (`$dir/none-only` does not exist, which `PATH` tolerates. `lib/env.sh` resolves the project root from the working directory, so run the `bash -c` from a repository as the file's other cases do, `cd "$(make_repo "$good")"` first. Follow the file's own `fail` and scratch-directory conventions if they differ from this sketch.)

- [ ] **Step 3: Run, expect failure.** `bash tests/env.test.sh` — expected: three failures for `timeout_bin_prefers_timeout_then_gtimeout` (`codeo_timeout_bin: command not found`).

- [ ] **Step 4: The function.** Add `codeo_timeout_bin` to `lib/env.sh` after `codeo_plans_dir`, and one line to the header's Functions list: `codeo_timeout_bin   prints timeout when it is on the PATH, else gtimeout (Homebrew's GNU coreutils), else nothing; always exits 0`.

- [ ] **Step 5: Run, expect pass.** `bash tests/run.sh env` — expected: `all cases passed`. `shellcheck lib/env.sh tests/env.test.sh tests/fixtures/stub-timeout.sh` — expected: no output.

- [ ] **Step 6: Commit** `fix: add codeo_timeout_bin, the one lookup of timeout then gtimeout (#355)` — the three files, staged by name.

**Proof of done:** `bash tests/run.sh env` prints `all cases passed` and exits 0, and `grep -c 'timeout_bin_prefers_timeout_then_gtimeout' tests/env.test.sh` prints `2`.

### Task 2: `review.sh status` and `run` use the lookup

Runs in this checkout. Files: `tests/review.test.sh`, `scripts/review.sh`.

**Interfaces.** Consumes `codeo_timeout_bin` and `tests/fixtures/stub-timeout.sh` from Task 1. Produces no new name; Task 3 relies on `status` printing `sign-in=yes` for a signed-in agy with no timeout binary, and on its probe being `<bin> -k 5 20 <command> usage`.

- [ ] **Step 1: Write the failing cases** in `tests/review.test.sh`, after `status_never_exits_non_zero`, and add the four names to the `for c in …` line. One helper builds the `PATH`s:

```bash
tstub="$plugin_root/tests/fixtures/stub-timeout.sh"

# timeout_paths: sets bare (a PATH with neither timeout nor gtimeout), gbin (a directory holding only a gtimeout stub),
# bothbin (timeout and gtimeout stubs) and tlog (the stubs' log, emptied).
timeout_paths() {
    local dir
    dir=$(mktemp -d -p "$scratch")
    bare=$(path_without "$dir/bare" agy timeout gtimeout)
    gbin=$dir/g bothbin=$dir/both tlog=$dir/log
    mkdir "$gbin" "$bothbin"
    ln -s "$tstub" "$gbin/gtimeout"
    ln -s "$tstub" "$bothbin/gtimeout"
    ln -s "$tstub" "$bothbin/timeout"
    : > "$tlog"
}

status_without_a_timeout_binary_reads_the_probe() {
    local repo bare gbin bothbin tlog
    timeout_paths
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    PATH=$bare AGY_STUB_MODE=ok run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq signed-in $'installed=yes\nsign-in=yes\nmodel=default\nclaude-model=no' "$out"
    PATH=$bare AGY_STUB_MODE=not-signed-in run_status "$repo"
    assert_eq signed-out "sign-in=no" "$(grep '^sign-in=' <<< "$out")"
    PATH=$bare AGY_STUB_EXIT_ALL=127 run_status "$repo"
    assert_eq could-not-run "sign-in=unknown" "$(grep '^sign-in=' <<< "$out")"
    assert_eq exit-127 0 "$rc"
}

status_uses_gtimeout_when_timeout_is_absent() {
    local repo bare gbin bothbin tlog
    timeout_paths
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    PATH=$gbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_status "$repo"
    assert_eq signed-in "sign-in=yes" "$(grep '^sign-in=' <<< "$out")"
    assert_eq probe "gtimeout -k 5 20 $stub usage" "$(cat "$tlog")"
    PATH=$gbin:$bare AGY_STUB_MODE=not-signed-in run_status "$repo"
    assert_eq signed-out "sign-in=no" "$(grep '^sign-in=' <<< "$out")"
    PATH=$gbin:$bare TIMEOUT_STUB_EXIT=137 run_status "$repo"
    assert_eq killed "sign-in=unknown" "$(grep '^sign-in=' <<< "$out")"
}

status_prefers_timeout_and_keeps_unknown_on_124() {
    local repo bare gbin bothbin tlog
    timeout_paths
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    PATH=$bothbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_status "$repo"
    assert_eq signed-in "sign-in=yes" "$(grep '^sign-in=' <<< "$out")"
    assert_eq probe "timeout -k 5 20 $stub usage" "$(cat "$tlog")"
    PATH=$bothbin:$bare TIMEOUT_STUB_EXIT=124 run_status "$repo"
    assert_eq timed-out "sign-in=unknown" "$(grep '^sign-in=' <<< "$out")"
    assert_eq exit 0 "$rc"
}

run_uses_gtimeout_when_timeout_is_absent() {
    local repo work log out err bare gbin bothbin tlog first
    timeout_paths
    agy_repo
    PATH=$gbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_split "$repo" qc "$work/criteria.md"
    assert_eq exit 0 "$rc"
    first=$(head -n 1 "$tlog")
    assert_eq bound "gtimeout -k 5 630 $stub --output-format" "${first%% json*}"
    : > "$tlog"
    PATH=$bothbin:$bare TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run_split "$repo" qc "$work/criteria.md"
    first=$(head -n 1 "$tlog")
    assert_eq prefers-timeout "timeout -k 5 630 $stub --output-format" "${first%% json*}"
}
```

  A `VAR=value` prefix on a function call is exported to the commands the function runs; the file's `AGY_STUB_MODE=… run_status` calls rely on it, and it holds for `PATH`. 630 is the default `review.agy.timeout` (600) plus the default grace (30).

  In the existing `run_works_without_timeout_and_never_calls_it_not_installed`, change `path_without "$mirror" agy timeout` to `path_without "$mirror" agy timeout gtimeout` and add `assert_eq no-gtimeout "" "$(PATH="$mirror" command -v gtimeout || true)"`.

- [ ] **Step 2: Run, expect failure.** `bash tests/review.test.sh` — expected failures, and no other: `status_without_a_timeout_binary_reads_the_probe — signed-in` and `— signed-out` (both `unknown` today); `status_uses_gtimeout_when_timeout_is_absent — signed-in`, `— probe`, `— signed-out`; `status_prefers_timeout_and_keeps_unknown_on_124 — probe` (today's line has no `-k 5`); `run_uses_gtimeout_when_timeout_is_absent — bound` (the log is empty).

- [ ] **Step 3: `status`.** In `scripts/review.sh` `status()`: declare `local bin` and `local -a bound=()`; after `agy_env_strip`, `bin=$(codeo_timeout_bin)` and, when it is not empty, `bound=("$bin" -k 5 20)`; the probe becomes `env "${agy_strip[@]}" ${bound[@]+"${bound[@]}"} "$command" usage > /dev/null 2>&1 < /dev/null || rc=$?`; the `case` reads `124 | 137 | 126 | 127) signin=unknown ;;`. Rewrite the comment above `status()` to say: the probe runs under `timeout -k 5 20`, or `gtimeout` when `timeout` is absent, or unbounded when neither is on the `PATH` (stock macOS); 124 and 137 are the bound ending it.

- [ ] **Step 4: `run`.** Replace the `if command -v timeout … fi` block (lines 641-643) with the same lookup: `bin=$(codeo_timeout_bin)` and, when not empty, `bound=("$bin" -k 5 "$((timeout + timeout_grace))")`. Declare `bin` with the function's locals. The comment above becomes: `Without timeout or gtimeout (stock macOS) agy runs unbounded by the shell; its own --print-timeout still applies.` In the header comment's `review.sh status` entry add nothing; the settings paragraph is unchanged.

- [ ] **Step 5: Run, expect pass.** `bash tests/run.sh review` — expected: `all cases passed` (`run_timed_out_by_the_helper`, `run_kills_a_descendant_agy_left_behind` and `status_strips_host_credentials_from_agys_environment` included). `shellcheck scripts/review.sh tests/review.test.sh` — expected: no output.

- [ ] **Step 6: Commit** `fix: review.sh status and run use timeout, then gtimeout, then no bound (#355)` — the two files, staged by name.

**Proof of done:** `bash tests/run.sh review` prints `all cases passed` and exits 0, and `grep -c 'status_without_a_timeout_binary_reads_the_probe\|status_uses_gtimeout_when_timeout_is_absent\|status_prefers_timeout_and_keeps_unknown_on_124\|run_uses_gtimeout_when_timeout_is_absent' tests/review.test.sh` prints `5` (four definitions and the one `for c in` line).

### Task 3: `doctor.sh`'s `agy` check uses the lookup

Runs in this checkout. Files: `tests/doctor.test.sh`, `scripts/doctor.sh`.

**Interfaces.** Consumes `codeo_timeout_bin` (Task 1), the stub (Task 1) and `status`'s behaviour (Task 2).

- [ ] **Step 1: Tighten the existing case and write the new one** in `tests/doctor.test.sh`; add the new name to the case list beside `doctor_agy_without_timeout_still_reports_installed`.

  `doctor_agy_without_timeout_still_reports_installed`: build the `PATH` with `path_without "$work/no-timeouts" timeout gtimeout` instead of `path_without_names timeout`, assert that neither name resolves, and replace the loose `grep -q '^ok agy: installed; sign-in '` with `grep -qxF 'ok agy: installed; sign-in yes; model default'`.

```bash
doctor_agy_uses_gtimeout_when_timeout_is_absent() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    local saved=$PATH tlog="$work/gtimeout.log"
    rm -rf "$work/gt"; mkdir -p "$work/gt"; : > "$tlog"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    PATH="$work/gt:$(path_without "$work/no-timeouts-g" timeout gtimeout)"
    TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run
    PATH=$saved
    grep -qxF 'ok agy: installed; sign-in yes; model default' <<<"$out" || fail "no signed-in agy row with only gtimeout: $out"
    grep -q '^gtimeout 40 bash .*/scripts/review\.sh status$' "$tlog" || fail "doctor's outer guard did not use gtimeout: $(cat "$tlog")"
    grep -qxF "gtimeout -k 5 20 $stub_agy usage" "$tlog" || fail "status did not probe under gtimeout: $(cat "$tlog")"
    ! grep -q '^timeout ' "$tlog" || fail "timeout was called: $(cat "$tlog")"
}
```

- [ ] **Step 2: Run, expect failure.** `bash tests/doctor.test.sh` — expected: `doctor_agy_uses_gtimeout_when_timeout_is_absent` fails on the outer guard (the log has the `-k 5 20` line from Task 2 but no `gtimeout 40` line). The tightened case already passes after Task 2; it is tightened here so the row is pinned.

- [ ] **Step 3: The check.** In `scripts/doctor.sh` replace lines 789-791 with the lookup: `agy_bound=()`, `agy_bin=$(codeo_timeout_bin)`, and `agy_bound=("$agy_bin" 40)` when it is not empty. The comment becomes: `Bounded by timeout, or gtimeout when timeout is absent; with neither (stock macOS) review.sh status runs unbounded, as its own probe does.` Leave the `plugin-allow` (line 109-111) and `wiki` (line 816) guards as they are.

- [ ] **Step 4: Run, expect pass.** `bash tests/run.sh doctor` — expected: `all cases passed`. `shellcheck scripts/doctor.sh tests/doctor.test.sh` — expected: no output.

- [ ] **Step 5: Commit** `fix: doctor's agy check is bounded by gtimeout when timeout is absent (#355)` — the two files, staged by name.

**Proof of done:** `bash tests/run.sh doctor` prints `all cases passed` and exits 0, and `grep -c 'doctor_agy_uses_gtimeout_when_timeout_is_absent' tests/doctor.test.sh` prints `2`.

### Task 4: The reference says which binaries bound agy

Runs in this checkout. Files: `tests/review-docs.test.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/355.md`. Documentation task; the *why* stays in this plan.

- [ ] **Step 1: Pin the new wording first.** In `tests/review-docs.test.sh`, at the end of `limits()`:

```bash
    grep -qF '`timeout`, or `gtimeout` when `timeout` is absent' "$page" || fail limits "$page does not name the timeout binaries in order"
    grep -qF 'unbounded when neither is on the `PATH`' "$page" || fail limits "$page does not say status runs unbounded without a timeout binary"
    if grep -qF 'where `timeout` is not installed' "$page"; then fail limits "$page still describes the bound by timeout alone"; fi
```

- [ ] **Step 2: Run, expect failure.** `bash tests/review-docs.test.sh` — expected: the three `FAIL limits:` lines above.

- [ ] **Step 3: `docs/review-engine.md`.** Three edits, in the page's own voice:
  - **Introduction** (line 27): `under a timeout (when `timeout` is on the PATH, …)` becomes `under a timeout (`timeout`, or `gtimeout` when `timeout` is absent; with neither, only agy's own `--print-timeout`)`.
  - **Settings** (line 207): after `the sign-in probe is `agy usage``, say the probe runs under `timeout`, or `gtimeout` when `timeout` is absent, for 20 seconds, and unbounded when neither is on the `PATH`; `sign-in=unknown` means the probe was stopped by that bound or could not run.
  - **Limits**, the bullet "A signed-out agy waits" (line 219): every call is made under `timeout`, or `gtimeout` when `timeout` is absent (Homebrew's coreutils on macOS); with neither, a review still has agy's own `--print-timeout`, and the `status` probe has no bound. Drop the phrase `where `timeout` is not installed`.

- [ ] **Step 4: `docs/troubleshooting.md`**, the **agy.** doctor row (line 403): after `` `sign-in not verified` means the probe timed out or could not run; it is checked again on first use. `` add one sentence: the checks use `timeout`, or `gtimeout` when `timeout` is absent, and run without a bound when neither is installed.

- [ ] **Step 5: The changelog fragment** `changelog.d/355.md`, in the form of `changelog.d/357.md`:

```markdown
Safe to bump mid-workflow: yes

- `review.sh status` reports `sign-in=yes` or `sign-in=no` on a machine with no `timeout` (stock macOS) instead of always `sign-in=unknown`, so `/codeo:doctor` no longer shows a signed-in agy as not verified there (#355).
- `review.sh status`, `review.sh run` and `/codeo:doctor`'s `agy` check use `gtimeout` when `timeout` is absent (#355).
```

- [ ] **Step 6: Run everything.** `bash tests/run.sh` — expected: `all cases passed`. `shellcheck lib/env.sh scripts/review.sh scripts/doctor.sh tests/env.test.sh tests/review.test.sh tests/doctor.test.sh tests/review-docs.test.sh tests/fixtures/stub-timeout.sh` — expected: no output. A failure in a file this plan does not touch (an inventory, links or changelog guard, say) is fixed here only if this change caused it; otherwise it is reported, not patched.

- [ ] **Step 7: Commit** `docs: the timeout binaries that bound agy, in the review engine reference and troubleshooting (#355)`.

**Proof of done:** `bash tests/run.sh` prints `all cases passed` and exits 0, and the `shellcheck` command of Step 6 prints nothing and exits 0.

## Acceptance criteria → tasks

| Criterion | Where |
|---|---|
| No `timeout` or `gtimeout`, stub exits 0 → `sign-in=yes` | Task 2, `status_without_a_timeout_binary_reads_the_probe` |
| No timeout binary, stub exits 1 → `sign-in=no` | Task 2, same case |
| Only `gtimeout`: `status`, `run` and doctor's `agy` check use it; doctor reports `sign-in yes` | Task 2 (`status_uses_gtimeout…`, `run_uses_gtimeout…`), Task 3 |
| `timeout` on `PATH`: unchanged, `unknown` on 124 | Task 2, `status_prefers_timeout_and_keeps_unknown_on_124`; the existing cases |
| `bash tests/run.sh` passes with the new cases, `shellcheck` clean | Task 4, Step 6 |
| `docs/review-engine.md` states the binaries (Key Requirements) | Task 4 |
