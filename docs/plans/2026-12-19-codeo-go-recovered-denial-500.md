# `codeo go` survives a recovered permission denial Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo go <N>` starts the issue's container when the headless `/codeo:init` run reports `permission_denials` but still pushed its one branch holding `.codeo/<N>/init.md`, and keeps failing closed, without the sign-out hint, when a denied run pushed no branch.

**Architecture:** In `cmd_go` the denial list is still read and validated where it is today, but it no longer stops the command by itself. The existing `verify` lookup (`go_branches <N> verify`) runs next and decides: no branch plus denials is the `init: the run was denied permission (<tools>)` failure, printed through `go_fail` so the sign-out hint is not added (Q1); several branches is the unchanged `verify` failure (Q2); exactly one branch plus denials prints one `codeo: note:` line on stderr and goes on to `go_start_container`. Every earlier check (exit status, JSON, object, `subtype`, `is_error`, `permission_denials` being a list) is untouched and keeps the hint.

**Tech Stack:** bash 4.3+ (`.devcontainer/codeo`, rendered from `templates/containers/.devcontainer/codeo`), `jq`, the stubbed-host test harness in `tests/fixtures/codeo-command-lib.sh`.

**Spec:** issue #500 and `.codeo/500/plan.md` (Q1-Q4 answered). No reference doc: the change is one branch of one function.

```mermaid
flowchart TD
    A[claude -p exits 0, JSON object,<br/>subtype success, is_error false,<br/>permission_denials is a list] --> B[go_branches N verify]
    B -->|lookup failed| V0[go: verify: lookup error<br/>exit 1]
    B -->|no branch| C{denials?}
    C -->|yes| D[go: init: the run was denied permission tools<br/>+ result text, no sign-out hint<br/>exit 1]
    C -->|no| E[go: verify: the run pushed no branch ...<br/>exit 1]
    B -->|several branches| F[go: verify: several branches hold ...<br/>exit 1, denials not mentioned]
    B -->|one branch| G{denials?}
    G -->|yes| H[note: go: init: recovered from<br/>permission denial s tools]
    G -->|no| I[go_start_container]
    H --> I
```

## Global Constraints

- **Edit the template, then render.** The source is `templates/containers/.devcontainer/codeo`; `.devcontainer/codeo` is its rendered copy and is what the tests run. After editing the template run, from the repository root, `bash scripts/containers.sh --stamp` and then `bash scripts/containers.sh --force`; never edit `.devcontainer/codeo` by hand. `templates/containers.manifest` is rewritten by `--stamp`, never by hand. `tools/man-embed.sh` is not needed: `codeo.1` does not change.
- **Exact strings.** The note is `codeo: note: go: init: recovered from permission denial(s) (<tools>)` on stderr, `<tools>` being the existing comma-and-space list (`Bash, Write`; an entry without a string `tool_name` is `unknown`). It follows the form of the neighbouring `codeo: note: go: board: …` and `codeo: note: go: leases: …` lines. The failure stays `codeo: go: init: the run was denied permission (<tools>)`, byte for byte.
- **Sign-out hint (Q1).** `codeo: go: init: if claude is signed out, sign in with codeo shell home` is no longer printed for the denied-permission failure. It is still printed, home container only, for every other `init` failure, exactly as today.
- **Several branches (Q2).** Denials plus several branches is the existing `go: verify: several branches hold …` line and nothing else: no note, no denied line.
- **Fail-closed checks unchanged.** Non-zero `claude` exit, invalid JSON, non-object JSON, `subtype` other than `success`, `is_error` true and a non-list `permission_denials` fail as today, before any lookup.
- **stdout is unchanged.** On success `codeo go` still prints exactly `<kind>: <name>`, `branch: <branch>`, `host: <host>`; the note goes to stderr.
- **Out of scope (from the issue).** `hooks/home-guard.sh`, `codeo done`, `codeo issue`.
- **The suite has no single-test filter** (`shell`: `bash tests/run.sh`). The narrow proof for a task is the file's own runner, `bash tests/codeo-command-go-done-serve.test.sh`, which runs every case in it; Task 3 ends with the whole suite and the checks the issue names.
- **Documentation.** `docs/troubleshooting.md` moves (Task 2) and `changelog.d/500.md` is added (Task 2). `.devcontainer/codeo.1` does not move: its `codeo go` paragraph says only that a failed step prints `codeo: go: <step>: <reason>` and the later steps do not run, which stays true.
- **No invariants document, shared environment or `wiki` module is configured**, so there are no invariant checks, no `Needs lease:` tasks and no wiki pages. The lock's `host` is `container`: every task runs in this session's shell, none carries `Runs on:`.
- **Footprint check.** In flight: #342 (`qc`, sent back to `plan`), #362 (`plan`), #495 (`close`, pull request open). #342 and #495 both change `docs/troubleshooting.md`, in other entries (lines 9/257/283 and line 433; this plan edits 168-172): proceed and coordinate for both (Q3, Q4). Nothing else overlaps; no `exclusive` resource applies (no file here is under `skills/**` or matches `tests/*-skill.test.sh`).

## Review Focus

- **A denied run that pushed several branches.** Expect the `verify` line alone (Q2). Pinned in Task 1 (`t_go_denials_with_several_branches_is_the_verify_line`).
- **A denial entry with no usable `tool_name`** (`[{"x":1}]`, or a bare string in the list) on a recovered run. Expect the note to say `(unknown)` and the container to start, never a raw `jq` error. Pinned in Task 1 (the `unknown` sub-case of `t_go_recovered_denial_starts_the_container`).
- **A non-denial `init` failure in a home container still carries the hint.** Narrowing the hint must not remove it from `subtype`/`is_error` failures. Pinned in Task 1 (`t_go_unsuccessful_run_in_the_home_container_keeps_the_hint`); the non-zero-exit case is already pinned by `t_go_signed_out_claude_stops_at_init_with_the_hint`.
- **The branch lookup itself fails after a denied run** (network down between the run and `verify`). Expect one `codeo: go: verify: <git's message>` line and nothing started; the denial is then not reported. No test: the harness has no switch that fails the lookup only after `claude` ran. It holds by construction, because `go_branches` exits before `denied` is consulted; the reviewer checks that ordering by reading.
- **A re-run of `codeo go <N>` after a recovered run.** Expect today's `go: branch: #N already has <branch>; for a lost container run: codeo issue N <branch> …` line, which already names the way forward; this plan does not change it and `t_go_existing_branch_stops_before_the_board` already pins it.

---

## File Structure

- Modify: `templates/containers/.devcontainer/codeo` — `cmd_go`, the lines from `denied=$(jq -r …)` to `branch=${found[0]}`; its `codeo-template:` stamp (by `--stamp`).
- Modify (rendered, by `--force`): `.devcontainer/codeo`.
- Modify (by `--stamp`): `templates/containers.manifest`.
- Modify: `tests/codeo-command-go-done-serve.test.sh` — one changed case, four new cases, the `cases=( … )` array.
- Modify: `docs/troubleshooting.md` — the entry **A `codeo go` whose headless init or verify failed**.
- Create: `changelog.d/500.md`.

### Task 1: Recovered denials start the container; denied runs without a branch fail without the hint

**Files:**
- Modify: `templates/containers/.devcontainer/codeo`
- Modify (generated): `.devcontainer/codeo`, `templates/containers.manifest`
- Test: `tests/codeo-command-go-done-serve.test.sh`

**Interfaces:**
- Consumes (test harness, `tests/fixtures/codeo-command-lib.sh` and this file): `go_setup <name>` (clone home; stub `claude` prints `$cm_dir/claude_out`, exits `$cm_dir/claude_rc`, and makes the lookup see the branches in `$cm_dir/has_after` / `$cm_dir/branches_after`, `feat/5-x` by default), `go_container_setup <name>` (the same with a home container; set `cm_cwd="$cm_dir/h"` before the run), `done_run go 5` (sets `cm_status`, `cm_out`, `cm_err`, writes stderr to `$cm_dir/err` and calls to `$cm_dir/calls`), `fail <message>`, `$current`.
- Consumes (`cmd_go`): `go_fail <step> <reason> [<result>]` (prints the line and the indented result, exits 1, no hint), `go_init_fail <reason>` (the same plus the hint in a home container), `go_branches <N> verify`, the locals `denied`, `result`, `out`, `found`, `branch`.
- Produces: no new function. The stderr line `codeo: note: go: init: recovered from permission denial(s) (<tools>)`.

- [ ] **Step 1: Change the existing `denied` sub-case** of `t_go_stops_on_each_init_failure` so it describes a run that pushed nothing: in its setup `case`, the `denied)` arm also runs `rm -f "$cm_dir/has_after" "$cm_dir/branches_after"`; in its assertion `case`, the `denied)` arm becomes

```bash
denied) [[ "$(head -n 1 "$cm_dir/err")" == "codeo: go: init: the run was denied permission (Bash, Write)" ]] && grep -q '^    blocked$' "$cm_dir/err" || fail "$c: $cm_err" ;;
```

- [ ] **Step 2: Write the four new cases**, placed directly after `t_go_stops_on_each_init_failure`, and list each in `cases=( … )` directly after `t_go_stops_on_each_init_failure`.

```bash
t_go_recovered_denial_starts_the_container() {
    local c want
    for c in one two unknown; do
        go_setup "$current-$c"
        case $c in
            one) want="Bash"
                echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"tool_name":"Bash"}]}' >"$cm_dir/claude_out" ;;
            two) want="Bash, Write"
                echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"tool_name":"Bash"},{"tool_name":"Write"}]}' >"$cm_dir/claude_out" ;;
            unknown) want="unknown, unknown"
                echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"x":1},"Bash"]}' >"$cm_dir/claude_out" ;;
        esac
        done_run go 5
        [[ "$cm_status" -eq 0 ]] || fail "$c: exit $cm_status, err: $cm_err"
        [[ "$cm_out" == $'container: codeo-alice-5\nbranch: feat/5-x\nhost: pool2' ]] || fail "$c: stdout: $cm_out"
        [[ "$(grep -c "^codeo: note: go: init: recovered from permission denial(s) ($want)\$" "$cm_dir/err")" -eq 1 ]] || fail "$c: stderr: $cm_err"
        ! grep -q '^codeo: go: ' "$cm_dir/err" || fail "$c: a failure line: $cm_err"
        ! grep -qi 'jq:' "$cm_dir/err" || fail "$c: raw jq error: $cm_err"
        grep -q '^home-launch.sh start 5 feat/5-x' "$cm_dir/calls" || fail "$c: container not started: $(cat "$cm_dir/calls")"
    done
}

t_go_denied_run_without_a_branch_has_no_sign_out_hint() {
    go_container_setup "$current"
    rm -f "$cm_dir/has_after" "$cm_dir/branches_after"
    echo '{"subtype":"success","is_error":false,"result":"blocked","permission_denials":[{"tool_name":"Bash"}]}' >"$cm_dir/claude_out"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == $'codeo: go: init: the run was denied permission (Bash)\n    blocked' ]] || fail "stderr: $cm_err"
    ! grep -q 'home-launch.sh start' "$cm_dir/calls" || fail "container step ran"
}

t_go_denials_with_several_branches_is_the_verify_line() {
    go_setup "$current"
    printf 'feat/5-x\nfeat/5-y\n' >"$cm_dir/has_after"
    cp "$cm_dir/has_after" "$cm_dir/branches_after"
    echo '{"subtype":"success","is_error":false,"result":"all done","permission_denials":[{"tool_name":"Bash"}]}' >"$cm_dir/claude_out"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$(grep -c '^codeo: ' "$cm_dir/err")" -eq 1 ]] || fail "not one codeo line: $cm_err"
    grep -q '^codeo: go: verify: several branches hold .codeo/5/init.md (feat/5-x feat/5-y)' "$cm_dir/err" || fail "stderr: $cm_err"
    ! grep -q '^home-launch.sh' "$cm_dir/calls" || fail "container step ran"
}

t_go_unsuccessful_run_in_the_home_container_keeps_the_hint() {
    go_container_setup "$current"
    echo '{"subtype":"error_max_turns","is_error":false,"result":"ran out"}' >"$cm_dir/claude_out"
    cm_cwd="$cm_dir/h"
    done_run go 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$(sed -n 1p "$cm_dir/err")" == "codeo: go: init: the run did not succeed (error_max_turns)" ]] || fail "stderr: $cm_err"
    [[ "$(tail -n 1 "$cm_dir/err")" == "codeo: go: init: if claude is signed out, sign in with codeo shell home" ]] || fail "stderr: $cm_err"
}
```

If the home-container stubs record the start under another name than `home-launch.sh start` (compare `t_go_runs_in_the_home_container`, which reads `done_execs`), use that case's way of proving "not started" in `t_go_denied_run_without_a_branch_has_no_sign_out_hint`; the assertion's meaning stays: no container start was attempted.

- [ ] **Step 3: Run to verify they fail.** Run `bash tests/codeo-command-go-done-serve.test.sh`. Expected: exit 1 with `FAIL` lines for `t_go_recovered_denial_starts_the_container` (exit 1 on each sub-case), `t_go_denied_run_without_a_branch_has_no_sign_out_hint` (the hint is the last stderr line) and `t_go_denials_with_several_branches_is_the_verify_line` (the line is `go: init:`, not `go: verify:`). `t_go_unsuccessful_run_in_the_home_container_keeps_the_hint` and the changed `denied` sub-case pass already: they pin behaviour that must not move.

- [ ] **Step 4: Change `cmd_go` in `templates/containers/.devcontainer/codeo`.** Keep the two `jq` statements that validate `permission_denials` and compute `denied`. Delete the line `[[ -z "$denied" ]] || go_init_fail "the run was denied permission (${denied})"`. The block after it becomes:

```bash
    out=$(go_branches "$n" verify) || exit 1
    if [[ -z "$out" ]]; then
        [[ -z "$denied" ]] || go_fail init "the run was denied permission (${denied})" "$result"
        go_fail verify "the run pushed no branch holding .codeo/$n/init.md; nothing started" "$result"
    fi
    mapfile -t found <<<"$out"
    [[ ${#found[@]} -eq 1 ]] ||
        go_fail verify "several branches hold .codeo/$n/init.md (${found[*]}); pass one: codeo issue $n <branch>" "$result"
    branch=${found[0]}
    [[ -z "$denied" ]] || echo "codeo: note: go: init: recovered from permission denial(s) (${denied})" >&2
```

Update the comment above `cmd_go` (the block that describes the steps, near `# Ready card starts; init runs with CODEO_LAUNCH=caller …`) with one sentence: a run that reports permission denials but pushed its one branch is a note, not a failure; a denied run that pushed none stops at init without the sign-out hint.

- [ ] **Step 5: Stamp and render.** Run `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`, then `bash scripts/containers.sh --check`. Expected: `--check` exits 0; `git status --short` lists exactly `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo`, `templates/containers.manifest` and the test file; `git diff templates/containers.manifest` changes only the `.devcontainer/codeo` line.

- [ ] **Step 6: Run to verify the cases pass.** Run `bash tests/codeo-command-go-done-serve.test.sh`. Expected: `all cases passed`, exit 0.

- [ ] **Step 7: Commit** the four files by name: `fix: codeo go starts the container when init recovered from a permission denial (#500)`.

**Proof of done (Task 1):** `bash tests/codeo-command-go-done-serve.test.sh` prints `all cases passed` and exits 0, and `bash scripts/containers.sh --check` exits 0; the Step 3 run exited 1 with the three `FAIL` cases named there.

### Task 2: Documentation — the troubleshooting entry and the changelog fragment

**Files:**
- Modify: `docs/troubleshooting.md`
- Create: `changelog.d/500.md`

**Interfaces:**
- Consumes: the exact strings from Global Constraints.
- Produces: nothing a later task reads.

- [ ] **Step 1: Edit the entry "A `codeo go` whose headless init or verify failed"** in `docs/troubleshooting.md` (three bullets: Symptom, Cause, Fix). Change only these three things, keeping every other sentence as it is:
  1. **Symptom:** where it says `go: init:` "says the run did not succeed or was denied permission", say that `the run was denied permission (<tools>)` appears only when the run was denied a tool and pushed no branch holding `.codeo/<N>/init.md`. Add one sentence: a `codeo: note: go: init: recovered from permission denial(s) (<tools>)` line on stderr is not a failure: a tool call was denied (by a permission rule or a hook such as `hooks/home-guard.sh`), the run finished another way, and the container started.
  2. **Cause:** the last sentence, "When the home is a container and the run fails, `go` adds `if claude is signed out, sign in with codeo shell home`", gains "except for the denied-permission failure: that run answered, so `claude` was signed in".
  3. **Fix:** add one sentence: for `the run was denied permission (<tools>)`, read the result text for what was refused, then run `/codeo:init #<N>` in the home container (`codeo shell home`), where a refused call can be answered.
- [ ] **Step 2: Create `changelog.d/500.md`** with exactly:

```markdown
Config schema: 1 (unchanged)
Shared state: none
Safe to bump mid-workflow: yes

- `codeo go <N>` starts the issue's container when the headless `/codeo:init` run was denied a tool call, recovered, and pushed its branch; it prints `codeo: note: go: init: recovered from permission denial(s) (<tools>)` on stderr instead of stopping at `init` (#500).
- A denied run that pushed no branch still stops with `codeo: go: init: the run was denied permission (<tools>)`, now without the `if claude is signed out` hint, which did not apply (#500).
```

- [ ] **Step 3: Verify.** Run `bash tools/changelog.sh cat` and expect both bullets with `(#500)` in its output, exit 0. Run `bash tests/run.sh docs changelog readme quickstart` and expect exit 0 (the documentation-reading test files).
- [ ] **Step 4: Commit** both files by name: `docs: troubleshooting and changelog for the recovered-denial note (#500)`.

**Proof of done (Task 2):** `bash tools/changelog.sh cat` exits 0 and prints both `(#500)` bullets; `bash tests/run.sh docs changelog readme quickstart` exits 0.

### Task 3: The whole gate

**Files:** none changed (a failure here is fixed in the task that owns the file, then this task is run again).

**Interfaces:**
- Consumes: Tasks 1 and 2, committed.
- Produces: the evidence for the issue's third acceptance criterion.

- [ ] **Step 1:** `bash scripts/containers.sh --check` — exit 0.
- [ ] **Step 2:** `bash tools/shellcheck.sh` — exit 0, no findings.
- [ ] **Step 3:** `bash tests/mac-check.sh` — exit 0.
- [ ] **Step 4:** `bash tests/run.sh` — exit 0 (it runs `tests/template-manifest.test.sh` and `tests/containers.test.sh`, which fail a template changed without a new revision or a copy that differs from its template).

**Proof of done (Task 3):** all four commands above exit 0, run in that order from the repository root on the committed tree (`git status --short` prints nothing).
