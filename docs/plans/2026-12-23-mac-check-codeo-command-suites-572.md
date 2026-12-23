# mac-check: run the `codeo-command` suites Implementation Plan (#572)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tests/mac-check.sh` on a Mac runs all seven `tests/codeo-command*.test.sh` suites and passes.

**Architecture:** One new pattern, `^codeo-command`, in `tests/mac-check.sh`. The work is in the test code: the shared harness takes `bash`, `flock`, `jq` and the hash tool from the host instead of `/usr/bin` and `/bin`, works from a physical (symlink-free) scratch path, and every GNU-only call goes through a small helper in `tests/portable-helpers.sh`. The static portability scan is extended to the seven suites first, so a new GNU-only call fails in Linux CI and not only on a Mac.

**Tech Stack:** bash 4.3+, the `tests/*.test.sh` harness (`bash tests/run.sh <pattern>`), `tools/shellcheck.sh`.

**Spec:** the answers in `.codeo/572/plan.md` (Q1-Q7).

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| `flock` on a Mac (Q1) | Required; `docs/gate.md` says `brew install flock`. | Skipping the cases that reach the lock. |
| GNU-only test code (Q2) | Port all of it; skip, with the reason in the code, only what cannot run on macOS. | Porting only what aborts a file. |
| Product bugs a Mac run exposes (Q3) | Small ones fixed here, in the template; larger ones filed and their case skipped with the issue number. | Test files only. |
| Where the helpers live | `tests/portable-helpers.sh`, sourced by the harness. | A copy in each suite. |
| Hang guard in the update case | `timeout`, else `gtimeout`, else `perl`'s `alarm`, so it never skips. | Skipping on a Mac without coreutils. |
| Gating the suites | Name them by pattern in `mac-check.sh`. | Skipping failing files on Darwin. |

## Global Constraints

- No invariants document and no shared environment are configured; no task needs a lease.
- `.devcontainer/codeo` is **not** added to the `/bin/bash -n` loop (acceptance criterion 2).
- `.devcontainer/codeo` is rendered from `templates/containers/.devcontainer/codeo`. Never edit the copy alone (Task 10 has the steps).
- Every skip prints `skip <case>: <reason>`. `tests/run.sh` shows that line only when the suite fails, so the reason must also be plain in the code.
- #571 edits the terminal cases in `tests/codeo-command-go-done-serve.test.sh` and #568 edits the harness and several suites. Keep edits to the lines named here. If either has merged, merge `origin/main` first and re-apply the change to the new code; #571 removes the `pkill` in the TERM case.
- Documentation: `docs/gate.md` and `CONTRIBUTING.md` move. No diagram changes. No wiki module.

## File Structure

| File | Change |
|---|---|
| `tests/gnu-free.test.sh` | Scan the seven suites and the harness; new patterns for `stat -c`, `find -printf`, `script -c`. |
| `tests/portable-helpers.sh` | `mode_of`, `modes_of`, `mtime_inode_of`, `file_state`, `make_pty_run`. |
| `tests/fixtures/codeo-command-lib.sh` | Sources the helpers; host tools in the tool directory; physical scratch path; portable hash in `mksums.sh`. |
| `tests/codeo-command*.test.sh` | Ported call sites. |
| `tests/mac-check.sh`, `tests/ci-workflow.test.sh` | The pattern and its guard. |
| `docs/gate.md`, `CONTRIBUTING.md`, `changelog.d/572.md` | Documentation. |

## Tasks

### Task 1: The portability scan covers the seven suites (red)

**Files:** Modify `tests/gnu-free.test.sh`.

- [ ] **Step 1: Scan the suites.** Extend `macos_tests` and add the harness to the scan:

```bash
macos_tests=(cmd-mode codeo-command codeo-command-cases codeo-command-check codeo-command-go-done-serve
    codeo-command-rm codeo-command-update codeo-command-update-2 serve serve-portable host install intake portable-time)
macos_libs=(codeo-command-lib)
bsd_re='stat[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*-c|find[[:space:]].*[[:space:]]-printf|script(_abs)?"?[[:space:]]+-[a-zA-Z]*c[[:space:]]'
```

- [ ] **Step 2: One loop for both lists.** Replace the `for f in "${macos_tests[@]}"` loop with:

```bash
    local paths=()
    for f in "${macos_tests[@]}"; do paths+=("tests/$f.test.sh"); done
    for f in "${macos_libs[@]}"; do paths+=("tests/fixtures/$f.sh"); done
    for f in "${paths[@]}"; do
        while IFS= read -r line; do
            n=${line%%:*}
            [[ $line =~ ^[0-9]+:[[:space:]]*(#|$) ]] && continue
            [[ $line == *'gnu-free: ok'* ]] && continue
            if [[ $line =~ $gnu_re ]]; then
                fail "$f:$n holds a GNU-only form: ${line#*:}"
            elif [[ $line =~ $sha_pipe_re ]]; then
                fail "$f:$n pipes through sha256sum: ${line#*:}"
            elif [[ $line =~ $bsd_re && $line != *'stat -f'* ]]; then
                fail "$f:$n holds a form BSD tools reject: ${line#*:}"
            fi
        done < <(grep -n '' "$repo/$f")
    done
```

- [ ] **Step 3: Self-test the pattern.** Add to `scanner_catches_tricky_gnu_and_sha_forms`:

```bash
    for s in 'stat -c %a f' "find . -printf '%p'" 'script -qec "$cmd" f' 'script -qc x f' '"$script_abs" -qec "$cmd" f'; do
        [[ $s =~ $bsd_re ]] || fail "bsd_re missed: $s"
    done
    for s in "printf '%s' x" 'go_need_script || return 0' 'script_abs=$(command -v script)'; do
        [[ ! $s =~ $bsd_re ]] || fail "bsd_re falsely flagged: $s"
    done
```

- [ ] **Step 4: Proof (expected red).** `bash tests/run.sh '^gnu-free.test'` fails, naming lines in `codeo-command`, `-check`, `-rm`, `-update`, `-update-2`, `-go-done-serve` and `codeo-command-lib.sh`, and no line of any other file. It stays red until Task 6.
- [ ] **Step 5: Commit.**

### Task 2: The harness works on a Mac's paths and tools

**Files:** Modify `tests/fixtures/codeo-command-lib.sh`, `tests/codeo-command.test.sh`, `tests/codeo-command-check.test.sh`, `tests/codeo-command-update-2.test.sh`.

- [ ] **Step 1: Failing case** in `tests/codeo-command.test.sh`, added to its `cases` list:

```bash
# The tool directory holds the host's own bash and lock and hash tools: on a Mac /usr/bin and /bin have bash 3.2 and no flock.
t_harness_tool_dir_has_the_hosts_tools() {
    cm_setup "$current"
    [[ "$cm_dir/sys/bash" -ef "$bash_abs" ]] || fail "sys/bash is not $bash_abs"
    local t
    for t in flock jq sha256sum shasum; do
        command -v "$t" >/dev/null 2>&1 || continue
        [[ -x "$cm_dir/sys/$t" ]] || fail "sys/$t is missing"
    done
    [[ "$scratch" == "$(cd "$scratch" && pwd -P)" ]] || fail "scratch is not a physical path: $scratch"
}
```

- [ ] **Step 2: Red.** `mkdir -p /tmp/t572 && ln -sfn /tmp /tmp/t572/link && TMPDIR=/tmp/t572/link bash tests/codeo-command.test.sh` fails with `sys/shasum is missing` and `scratch is not a physical path`, along with the path-comparison cases.
- [ ] **Step 3: Harness.** In the library: `scratch=$(cd "$(mktemp -d)" && pwd -P)`; source the helpers beside `system-mirror.sh` with `source "$repo/tests/portable-helpers.sh"` (after `repo=` is set); take `bash flock jq sha256sum shasum` out of the mirror loop and add after it:

```bash
# These come from the host's own PATH: a Mac's /usr/bin and /bin hold bash 3.2, no flock, and maybe no jq or sha256sum.
ln -sf "$bash_abs" "$cm_sys_shared/bash"
for cm_t in flock jq sha256sum; do
    cm_p=$(command -v "$cm_t" 2>/dev/null) || continue
    ln -sf "$cm_p" "$cm_sys_shared/$cm_t"
done
# shasum is a script that looks beside itself, so it gets a wrapper, not a link.
if cm_p=$(command -v shasum 2>/dev/null); then
    printf '#!/bin/sh\nexec "%s" "$@"\n' "$cm_p" >"$cm_sys_shared/shasum"
    chmod +x "$cm_sys_shared/shasum"
fi
unset cm_t cm_p
```

- [ ] **Step 4: `mksums.sh`** (same file) picks the tool itself; replace `h=$(body "${key##*/}" | sha256sum)` with:

```bash
    if command -v sha256sum >/dev/null 2>&1; then h=$(body "${key##*/}" | sha256sum) # gnu-free: ok
    else h=$(body "${key##*/}" | shasum -a 256); fi
```

- [ ] **Step 5: "No hash tool" cases remove both.** `codeo-command-check.test.sh` `nosha)` and every `rm -f "$cm_dir/sys/sha256sum"` in `t_update_shasum_fallback`'s two "neither" blocks become `rm -f "$cm_dir/sys/sha256sum" "$cm_dir/sys/shasum"` (the check case keeps its `bin/` path too). In the first block of that case, the `shasum` stub forwards to whichever real tool the host has:

```bash
    local real_sha
    real_sha=$(command -v sha256sum) || real_sha="$(command -v shasum) -a 256"
    printf '#!/bin/bash\necho "shasum $*" >>"%s/calls"\nshift 2\nexec %s "$@"\n' "$cm_dir" "$real_sha" >"$cm_dir/bin/shasum"
```

- [ ] **Step 6: Proof.** The Step 2 command passes, and `bash tests/run.sh '^codeo-command'` passes.
- [ ] **Step 7: Commit.**

### Task 3: `stat` and `find -printf`

**Files:** Modify `tests/portable-helpers.sh`, `tests/codeo-command.test.sh`, `-update.test.sh`, `-check.test.sh`.

- [ ] **Step 1: Helpers**, each one-liner keeping both forms on one line (GNU first: GNU's `stat -f` is a different query that succeeds):

```bash
# mode_of <path>: the octal permission bits. modes_of <path>...: the distinct ones.
mode_of() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }
modes_of() { local f; for f; do mode_of "$f"; done | sort -u; }
# mtime_inode_of <path>: name, mtime in seconds and inode.
mtime_inode_of() { stat -c '%n %Y %i' "$1" 2>/dev/null || stat -f '%N %m %i' "$1"; }
# file_state <path>: name, type, sub-second mtime and inode, so a rewrite in place shows.
file_state() { stat -c '%n %F %y %i' "$1" 2>/dev/null || stat -f '%N %HT %Fm %i' "$1"; }
```

- [ ] **Step 2: Call sites.** Every `stat -c %a <one path>` becomes `mode_of <path>`; every `stat -c %a <several> | sort -u` becomes `modes_of <several>`; `snap` in `-update` uses `mtime_inode_of "$f"`; `check_listing` in `-check` becomes:

```bash
check_listing() {
    find "$cm_home" "$cm_dir/inst" "$cm_dir/h" | sort | while IFS= read -r f; do file_state "$f"; done
    update_snapshot
}
```

- [ ] **Step 3: The listing must not be empty-handed.** It failed silently before on BSD, so add to `-check` and its `cases` list:

```bash
t_check_listing_sees_a_touched_file() {
    check_setup
    local before
    before=$(check_listing)
    [[ "$before" == *"$cm_dir/inst/codeo "* ]] || fail "listing has no state line for codeo: $before"
    sleep 1.1
    touch "$cm_dir/inst/codeo"
    [[ "$(check_listing)" != "$before" ]] || fail "a touched file left the listing unchanged"
}
```

- [ ] **Step 4: Proof.** `bash tests/run.sh codeo-command-check codeo-command-update '^codeo-command.test'` passes, and `bash tests/run.sh '^gnu-free.test'` no longer names a `stat` or `-printf` line.
- [ ] **Step 5: Commit.**

### Task 4: `sed -i` and the hang guard

**Files:** Modify `tests/codeo-command-rm.test.sh`, `-update-2.test.sh`, `-update.test.sh`.

- [ ] **Step 1: `sed -i`** becomes `edit_in_place <script> <file>` at all five sites (rm:851; update-2: the two checksum rewrites, `'s/  / */'`, and the CRLF one). BSD `sed` writes a letter `r` for `\r`, so the CRLF one passes a real carriage return: `edit_in_place "s/\$/$(printf '\r')/" "$cm_dir/body_SHA256SUMS"`, followed by `grep -q $'\r$' "$cm_dir/body_SHA256SUMS" || fail "fixture has no CRLF"`.
- [ ] **Step 2: Hang guard** in `t_update_hung_fetch_ends_within_the_timeout`: replace the `timeout_abs=` line and the wrapper's `printf` with:

```bash
    local guard
    if ! guard=$(command -v timeout || command -v gtimeout); then
        guard="$cm_dir/guard"
        printf '#!/bin/sh\nexec perl -e "alarm shift; exec @ARGV" "$@"\n' >"$guard"
        chmod +x "$guard"
    fi
    printf '#!/bin/bash\nexec "%s" 30 "%s" "%s/inst/codeo" "$@"\n' "$guard" "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
```

- [ ] **Step 3: Proof.** `bash tests/run.sh codeo-command-rm codeo-command-update` passes.
- [ ] **Step 4: Commit.**

### Task 5: `script(1)`

**Files:** Modify `tests/portable-helpers.sh`, `tests/codeo-command-go-done-serve.test.sh`, `-update.test.sh`.

- [ ] **Step 1: Helper.**

```bash
# make_pty_run <dest> <bash>: write "<dest> <transcript> <command>", which runs the command under script(1) so its
# output is a terminal. BSD script takes the command as arguments and needs -t 0 to write the transcript as it comes.
make_pty_run() {
    local script_abs
    script_abs=$(command -v script) || return 1
    cat >"$1" <<PTY
#!/bin/bash
if "$script_abs" --version >/dev/null 2>&1; then exec "$script_abs" -qec "\$2" "\$1"; fi # gnu-free: ok
exec "$script_abs" -q -t 0 "\$1" "$2" -c "\$2"
PTY
    chmod +x "$1"
}
```

In the generated script the last line's `"$2"` is the helper's bash argument, expanded when the file is written.

- [ ] **Step 2: `go_pty_setup`** writes `make_pty_run "$cm_dir/pty_run" "$bash_abs"` and pipes into `"$cm_dir/pty_run" "$cm_dir/tty" "\$cmd"` instead of `"$script_abs" -qec`. The TERM case does the same, keeping its `</dev/null`.
- [ ] **Step 3: `go_tty_run` and `cm_tty`** call `make_pty_run` for `$scratch/go-tty/pty_run` and `$cm_dir/pty_run` and run it with `</dev/null`: over `ssh`, where the gate runs, an inherited stdin can be a socket, which BSD `script` refuses.
- [ ] **Step 4: Proof.** `bash tests/run.sh codeo-command-go-done-serve codeo-command-update` passes, and `TMPDIR=/tmp/t572/link bash tests/codeo-command-go-done-serve.test.sh` prints no `skip` line for a tty case.
- [ ] **Step 5: Commit.**

### Task 6: The scan is green

- [ ] **Step 1: Proof.** `bash tests/run.sh '^gnu-free.test'` passes, `bash tools/shellcheck.sh` exits 0, and `bash tests/run.sh '^codeo-command'` passes. Any line still named is ported with the helpers above, never exempted unless it is a string a case only asserts on.

### Task 7: The pattern and its guard

**Files:** Modify `tests/ci-workflow.test.sh`, `tests/mac-check.sh`.

- [ ] **Step 1: Failing case**, added to the `cases` list:

```bash
mac_check_runs_every_codeo_command_suite() {
    local line selected f
    line=$(grep -E '^patterns=\(' "$repo/tests/mac-check.sh" || true)
    line=${line#patterns=(}
    line=${line%%)*}
    # shellcheck disable=SC2086  # the patterns are separate words
    selected=$(cd "$repo" && bash tests/run.sh --list $line 2>/dev/null || true)
    for f in "$repo"/tests/codeo-command*.test.sh; do
        [[ "$selected" == *"${f##*/}"* ]] || fail "mac-check does not run ${f##*/}"
    done
}
```

- [ ] **Step 2: Red.** `bash tests/run.sh ci-workflow` names all seven files.
- [ ] **Step 3:** Add `^codeo-command` to `patterns=(...)` in `tests/mac-check.sh`, keeping it on one line.
- [ ] **Step 4: Proof.** `bash tests/run.sh ci-workflow` passes.
- [ ] **Step 5: Commit.**

### Task 8: Documentation

**Files:** Modify `docs/gate.md` ("Setting up the Mac"), `CONTRIBUTING.md` ("Shellcheck and the macOS job").

- [ ] **Step 1: `docs/gate.md`.** Extend the first bullet after "the suites it runs use `jq`." with: "Install `flock` as well (`brew install flock`): `tests/mac-check.sh` runs the `codeo` command's suites, and `codeo` takes its lock with `flock`, which macOS does not ship."
- [ ] **Step 2: `CONTRIBUTING.md`.** In the `macos` paragraph say that the `codeo-command` suites are among the patterns and need `flock` and `jq`, and list the seven suites and the harness among what `tests/gnu-free.test.sh` scans, with `stat -c`, `find -printf` and `script -c` among the forms. Leave the measured timings as they are: they are records of past runs.
- [ ] **Step 3: Proof.** `grep -c 'brew install flock' docs/gate.md` prints `1` or more, and `grep -c 'codeo-command' CONTRIBUTING.md` prints `1` or more.
- [ ] **Step 4: Commit.**

### Task 9: Changelog fragment

- [ ] **Step 1:** Write `changelog.d/572.md`:

```markdown
Config schema: 1 (unchanged)
Shared state: none
Safe to bump mid-workflow: yes

- `tests/mac-check.sh` now runs the `codeo` command's test suites, so the Mac check covers `.devcontainer/codeo`; the Mac that runs it needs `flock` (`brew install flock`) (`#572`).
```

- [ ] **Step 2: Proof.** `bash tools/changelog.sh cat` prints the `#572` bullet.
- [ ] **Step 3: Commit.**

### Task 10: Run it on a Mac

Runs on: the engineer's host

The Mac needs Homebrew `bash`, `flock`, `jq` and `git`. Push the branch first. In a clone of the repository on the Mac:

- [ ] **Step 1:** `git fetch origin`
- [ ] **Step 2:** `git switch feat/572-mac-check-runs-no-codeo`
- [ ] **Step 3:** `git pull`
- [ ] **Step 4: Proof.** `bash tests/mac-check.sh` ends with `mac-check: suites ok` and exit 0. On failure, send the whole output back.
- [ ] **Step 5: For each failure** (expect more than one round, since a file that aborted early hid its later cases):
  - Test code: fix it in the suite or the helpers, in this session, with the Linux proof of the task that touched it.
  - A small bug in `codeo`: add a failing case, fix `templates/containers/.devcontainer/codeo`, then run `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`; proof `bash tests/run.sh '^codeo-command' template-manifest containers`. Say what it changes in `changelog.d/572.md`.
  - A larger bug: the engineer files it from a home checkout, and its case prints `skip <case>: <what fails on macOS> (#<issue>)` when `[[ $(command -p uname -s) == Darwin ]]` (the harness stubs `uname` only inside `codeo`'s own `PATH`).
  - A case that cannot run on macOS at all: the same skip line with its reason.
  - Push, and repeat from Step 3.

### Task 11: Whole suite

- [ ] **Step 1: Proof.** `bash tests/run.sh` exits 0 and `bash tools/shellcheck.sh` exits 0.
