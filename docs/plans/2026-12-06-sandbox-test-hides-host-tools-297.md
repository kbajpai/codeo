# Make tests/sandbox.test.sh independent of the host's tools — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tests/sandbox.test.sh` gives the same result on a host with a real `sbx`, `sbx.exe`, `git.exe`, `code` or `docker` in `/usr/bin` or `/bin` as on one with none (#297).

**Architecture:** The test builds one mirror directory per run: a link to every program in `/usr/bin` and `/bin` except a fixed list of hidden names. Every PATH the test hands the script becomes `<stub dir>:<mirror>`, so a stub deleted by a case is really absent. No other file reads `/usr/bin:/bin` any more, and a guard case keeps it so.

**Tech Stack:** bash, the repository's `tests/*.test.sh` pattern (`bash tests/run.sh <pattern>`).

**Spec:** none; the issue (`.codeo/297/issue.md`) and the answers to Q1-Q3 in `.codeo/297/plan.md` are the design.

## Global Constraints

- Only `tests/sandbox.test.sh` changes among code files. `.sbx/codeo-sandbox.sh` is untouched, and `pick_sbx` keeps its order (`CODEO_SBX`, then `sbx`, then `sbx.exe`).
- Hidden names, one list: `sbx sbx.exe git.exe code docker xcode-select ssh.exe cmd.exe` (Q2).
- No assertion is weakened or removed; the case that links `code` out by hand (`open_on_macos_without_code_is_one_line`) now uses the mirror and keeps every check.
- The suite's runs of real `git` keep `isolate_git_config`'s three variables; `real_git=$(command -v git)` is still resolved from the caller's PATH.
- Other test files with the same host leak are out of scope: if one fails in Task 4 it becomes a follow-up through `/codeo:issue`, not a change here.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- Changelog entry is the fragment `changelog.d/297.md`, never `CHANGELOG.md`.
- Documentation: `CONTRIBUTING.md`'s Tests section is the one page that moves (Task 3). `.sbx/README.md` and the other pages under `docs/` describe the script, not its test, and do not change. No wiki module is configured.
- No shared environment is configured, so no task carries a lease marker and every task runs in this checkout.

## Review Focus

- A host program linked in under another name (for example `/usr/bin/sbx` a symlink to `/usr/local/bin/sbx`): hidden by the link's own name, so it is absent. Pinned by Task 1's first case.
- A program present in both `/usr/bin` and `/bin`: the first directory wins, as on a real PATH. Pinned by Task 1's first case.
- A new case that writes `/usr/bin:/bin` straight into a PATH: caught by Task 2's guard case.

---

### Task 1: The mirror helper

**Files:**
- Modify: `tests/sandbox.test.sh` (new helper after `isolate_git_config`, line 42; new case; entry in the `cases=( … )` array)

**Interfaces:**
- Produces: `sandbox_hidden` (array of the hidden names above); `sb_mirror <dest> <src-dir>...` (fills `<dest>`, creating it, with a symlink to every entry of each source directory whose name is not in `sandbox_hidden`; the first source directory that has a name wins; a link that cannot be made is skipped); `mirror` (`$scratch/system`, built once at the top level by `sb_mirror "$mirror" /usr/bin /bin`).

- [ ] **Step 1: Write the failing case `sb_mirror_leaves_out_the_hidden_names`.** In a scratch `sys1` and `sys2` it creates an executable for every name in `sandbox_hidden`, plus `keep` in both and `only2` in `sys2`; runs `sb_mirror "$scratch/m" "$scratch/sys1" "$scratch/sys2"`; asserts with `fail` that no hidden name exists under `$scratch/m` (`[[ ! -e … && ! -L … ]]`), that `keep` and `only2` do, and that `readlink "$scratch/m/keep"` is `$scratch/sys1/keep`. Add it to `cases`.
- [ ] **Step 2: Run it to see it fail.**
  Run: `bash tests/sandbox.test.sh`
  Expected: aborts with `sandbox_hidden: unbound variable` or `sb_mirror: command not found` (exit non-zero), no `all cases passed`.
- [ ] **Step 3: Implement** `sandbox_hidden`, `sb_mirror` and the top-level `mirror` build in `tests/sandbox.test.sh`, with a comment saying why: a real tool in `/usr/bin` or `/bin` must not be found when a case deletes its stub. Use `ln -s` without `-f`, so the first directory wins; ignore a link that fails.
- [ ] **Step 4: Run it to see it pass.**
  Run: `bash tests/run.sh sandbox`
  Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** `tests/sandbox.test.sh` — `test: build a mirror of the host's tools without the hidden names (Refs #297)`.

**Proof of done:** `bash tests/run.sh sandbox` ends `all cases passed`.

### Task 2: Every PATH uses the mirror

**Files:**
- Modify: `tests/sandbox.test.sh` — the ten lines that build `…:/usr/bin:/bin` (in `sb_run` line 124, `sb_pick` 219, `sandbox_state_*` 241-267, `sandbox_path_prints_the_working_folder` 707, `shell_execs_bash_in_the_clone` 1285, `the_tracker_beside_a_bare_script_name_is_found` 1586), `open_on_macos_without_code_is_one_line` (1228-1235), the header comment (line 5), new case, `cases` array.

**Interfaces:**
- Consumes: `mirror` from Task 1.

- [ ] **Step 1: Write the failing case `no_path_is_built_from_the_system_directories`.** It counts the lines of `${BASH_SOURCE[0]}` that contain the text `/usr/bin` immediately followed by `:/bin`, searching for a pattern the file itself never spells out (`pat='/usr/bin'':/bin'`, with `grep -cF -- "$pat" file`), and calls `fail "$n line(s) still build a PATH from the system directories"` when the count is not 0. Add it to `cases`.
- [ ] **Step 2: Run it to see it fail.**
  Run: `bash tests/run.sh sandbox`
  Expected: `FAIL no_path_is_built_from_the_system_directories: 10 line(s) still build a PATH from the system directories`, exit 1.
- [ ] **Step 3: Replace** `/usr/bin:/bin` with `$mirror` in each of those lines (the `PATH="${SB_PATH-…}"` default in `sb_run` included). In `open_on_macos_without_code_is_one_line`, delete the `tools` directory loop and the `SB_PATH=` prefix: the default PATH now has no `code`. Reword the header comment to "plus a mirror of /usr/bin and /bin without the programs the script looks for". `SB_PATH` stays as an override hook.
- [ ] **Step 4: Run it to see it pass.**
  Run: `bash tests/run.sh sandbox`
  Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** — `test: run every sandbox case on the mirror PATH (Refs #297)`.

**Proof of done:** `bash tests/run.sh sandbox` ends `all cases passed`, and `grep -cF '/usr/bin:/bin' tests/sandbox.test.sh` prints `0`.

### Task 3: Documentation and changelog

**Files:**
- Modify: `CONTRIBUTING.md` (Tests section, after the paragraph on git isolation, line 35)
- Create: `changelog.d/297.md`

- [ ] **Step 1: `CONTRIBUTING.md`** gets one paragraph: `tests/sandbox.test.sh` runs the script on a mirror of `/usr/bin` and `/bin` that leaves out `sbx`, `sbx.exe`, `git.exe`, `code`, `docker`, `xcode-select`, `ssh.exe` and `cmd.exe` (the `sandbox_hidden` list), so a program installed on the machine cannot change a result; a new case that needs another host program to be absent adds its name to that list, and no case writes the system directories into a PATH itself.
- [ ] **Step 2: `changelog.d/297.md`** — header line `Safe to bump mid-workflow: yes`, a blank line, then one bullet: `tests/sandbox.test.sh` no longer fails on a host with a real `sbx`, `sbx.exe`, `git.exe`, `code` or `docker` installed, and the release clean-clone suite no longer fails for it; the script itself is unchanged (#297).
- [ ] **Step 3: Run the checks.**
  Run: `bash tests/run.sh changelog` — Expected: `all cases passed`.
  Run: `bash tools/changelog.sh cat` — Expected: prints the #297 bullet.
- [ ] **Step 4: Commit** both files — `docs: say how the sandbox test hides host tools (Refs #297)`.

**Proof of done:** the two commands in Step 3 give the results above.

### Task 4: Prove it on a host that has a real sbx

**Files:** none. Uses `sudo` in this container; no marker is needed, it runs in this session's shell.

- [ ] **Step 1: `sbx` present.**
  Run: `printf '#!/bin/sh\nexit 0\n' | sudo tee /usr/bin/sbx >/dev/null && sudo chmod +x /usr/bin/sbx && bash tests/sandbox.test.sh; sudo rm -f /usr/bin/sbx`
  Expected: `all cases passed` (criterion 1).
- [ ] **Step 2: `sbx.exe` present.** The same with `/usr/bin/sbx.exe`. Expected: `all cases passed` (criterion 2).
- [ ] **Step 3: Neither present** (the dev container as it is).
  Run: `bash tests/sandbox.test.sh`
  Expected: `all cases passed` (criterion 3).
- [ ] **Step 4: The release suite, in a clean clone with `sbx` present.**
  Run: `d=$(mktemp -d) && git clone -q . "$d/c" && printf '#!/bin/sh\nexit 0\n' | sudo tee /usr/bin/sbx >/dev/null && sudo chmod +x /usr/bin/sbx && (cd "$d/c" && bash tests/run.sh); sudo rm -f /usr/bin/sbx`
  Expected: ends `all cases passed` (criterion 4; this is the command `release.sh publish` runs in its clean clone). A failure in another file is reported, not fixed here.
- [ ] **Step 5: Placeholders gone.**
  Run: `ls /usr/bin/sbx /usr/bin/sbx.exe`
  Expected: both `No such file or directory`.

**Proof of done:** Steps 1-5 give the results above; they are recorded in `implement.md`, not committed as files.
