# Keep host tools out of the PATH of the other test files — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** No test file writes a system directory into a PATH, so a real `sbx`, `docker` or `code` in `/usr/bin` cannot change a result in any of them, and a guard fails the next line that does (#308).

**Architecture:** `sb_mirror` and its hidden-name list move out of `tests/sandbox.test.sh` into `tests/fixtures/system-mirror.sh` (`system_mirror`, `system_hidden`). Each affected test file builds one mirror per run and writes `PATH="<stubs>:$mirror"`. A new `tests/system-path.test.sh` scans every test file for a PATH that names a system directory, and `CONTRIBUTING.md` states the same rule.

```mermaid
flowchart LR
    subgraph before
      A1["PATH=stubs:/usr/bin:/bin"] --> B1["host sbx / docker / code reachable"]
    end
    subgraph after
      A2["PATH=stubs:$mirror"] --> M["mirror: links to /usr/bin and /bin<br/>minus system_hidden"]
      M --> B2["host sbx / docker / code absent"]
      G["tests/system-path.test.sh"] -. fails a line that names a system directory .-> A2
    end
```

**Tech Stack:** bash, the repository's `tests/*.test.sh` pattern (`bash tests/run.sh <pattern>`).

**Spec:** none; the issue (`.codeo/308/issue.md`) and the answers to Q1-Q5 in `.codeo/308/plan.md` are the design.

## Global Constraints

- Only files under `tests/`, `CONTRIBUTING.md` and `changelog.d/308.md` change. No script under test is edited (the issue rules it out); `pick_sbx` and every program lookup keep their behaviour.
- One list of hidden names, in the fixture: `system_hidden=(sbx sbx.exe git.exe code docker xcode-select ssh.exe cmd.exe)` (Q2). A file that needs another name absent appends it before it calls `system_mirror`. `git`, `curl` and `ssh` stay visible exactly as they are today.
- A "system directory" for the guard is `/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`, `/usr/local/bin` or `/opt/homebrew/bin`. A line is flagged when it mentions `PATH` and one of them stands as a whole PATH element: after `=`, `:`, `"` or `'`, before `:`, `"`, `'`, a space or the end of the line. Shebangs (`#!/usr/bin/env bash`) and `exec /usr/bin/uname` are not PATHs and pass. The fixture and the guard file are the only exemptions (Q3).
- Lines that put `$PATH` or `${PATH}` after a stub directory (`tests/serve.test.sh`'s `PATH="$scratch/bin:$PATH"`, about 20 lines) inherit the caller's PATH and name no system directory; they are not changed here and the guard does not flag them. Making them host-independent is not asked for by the issue.
- `tests/release.test.sh:730` builds its own mirror and writes no PATH from it; it stays (Q4).
- No assertion is weakened or removed. The sandbox test's guard case `no_path_is_built_from_the_system_directories` is replaced by the wider one in `tests/system-path.test.sh`, and its mirror case keeps every check.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- The suite's runs of real `git` keep their isolation variables; nothing here touches them.
- Changelog entry is the fragment `changelog.d/308.md`, never `CHANGELOG.md`.
- Documentation: `CONTRIBUTING.md`'s Tests section is the one page that moves (Task 6). No other page under `docs/` describes the test PATHs, and no wiki module is configured.
- No invariants document and no shared environment are configured, so nothing is checked against an invariant, no task carries a lease marker, and every task runs in this checkout. No task runs on the engineer's host (Q5).
- Footprint check against other workflows: #302 and #324 are at `init` with no footprint and no changed files; nothing overlaps. No path falls under the `skill` resource (`skills/**`, `tests/*-skill.test.sh`).

## Review Focus

- **Host stubs that run a real command with a forced PATH.** `tests/host-launch.test.sh:75` and `:265` sit inside heredoc'd stubs (`<<'STUB'`), so `$mirror` cannot be interpolated; the stub reads it from a file the setup writes. Pinned by Task 5's run.
- **A mirror link to a link.** The three tool lookups change from `PATH=/usr/bin:/bin command -v "$t"` to `PATH="$mirror" command -v "$t"`; `ln -sf "$p"` then links to a mirror link, which resolves to the same program. Pinned by those files' own cases.
- **`help-harness.sh` is shared by six test files.** Its `h_mirror` is built when the fixture is sourced, once per file. Pinned by Task 3's six runs.
- **The scan finds its own examples.** `tests/system-path.test.sh` names the directories on purpose and is exempt by file name; Task 2's synthetic cases prove the pattern on lines in a scratch file instead.

---

### Task 1: Record what fails today with a real tool in `/usr/bin`

**Files:** none. Runs in this session's shell with `sudo`; nothing is committed.

- [ ] **Step 1: Put placeholders in `/usr/bin`.** A placeholder prints a marker and fails, so a test that reaches one fails loudly.
  Run: `for n in sbx docker code; do printf '#!/bin/sh\necho "HOST-TOOL-REACHED %s" >&2\nexit 1\n' "$n" | sudo tee /usr/bin/$n >/dev/null && sudo chmod +x /usr/bin/$n; done; ls /usr/bin/sbx /usr/bin/docker /usr/bin/code`
  Expected: the three paths are listed.
- [ ] **Step 2: Run the ten files and the full suite.**
  Run: `bash tests/run.sh 2>&1 | tail -40; sudo rm -f /usr/bin/sbx /usr/bin/docker /usr/bin/code`
  Expected: the output names which files fail today (record the list in `implement.md`; `tests/init.test.sh` is #307). `tests/sandbox.test.sh` passes.
- [ ] **Step 3: Placeholders gone.**
  Run: `ls /usr/bin/sbx /usr/bin/docker /usr/bin/code`
  Expected: three `No such file or directory`.

**Proof of done:** Step 3's output, and the failing list written to `implement.md`.

### Task 2: The guard `tests/system-path.test.sh`

**Files:**
- Create: `tests/system-path.test.sh`

**Interfaces:**
- Produces: `system_path_hits <file>` (prints `<line-number>:<line>` for each line of the file that mentions `PATH` and names a system directory as a whole PATH element, per Global Constraints).

- [ ] **Step 1: Write the failing cases.** In the usual `cases=( … )` shape with `fail`, `current`, `scratch`:
  - `a_system_directory_in_a_path_is_caught`: writes a scratch file holding one line per form and asserts `system_path_hits` prints it: `PATH=/usr/bin:/bin`, `PATH="$dir/bin:/usr/bin"` (criterion 2), `PATH="/usr/local/bin:$PATH"`, `env -i PATH=/bin bash`, `PATH="$a:/opt/homebrew/bin:$b"`.
  - `a_path_without_a_system_directory_is_not_caught`: the same, for `PATH="$dir/bin:$mirror"`, `#!/usr/bin/env bash`, `exec /usr/bin/uname "$@"`, `for d in /usr/bin /bin; do` (no `PATH` on the line), `PATH="$scratch/bin:$PATH"`.
  - `no_test_writes_a_system_directory_into_a_path`: runs `system_path_hits` over `tests/*.sh` and `tests/fixtures/*.sh` except `tests/fixtures/system-mirror.sh` and itself, and calls `fail "<file>:<line>: <text>"` for each hit.
- [ ] **Step 2: Run it to see it fail.**
  Run: `bash tests/system-path.test.sh`
  Expected: aborts with `system_path_hits: command not found` (exit non-zero).
- [ ] **Step 3: Implement `system_path_hits`** with a bash regex over each line (no pipe into `grep -q`).
- [ ] **Step 4: Run it.**
  Run: `bash tests/system-path.test.sh`
  Expected: the two synthetic cases pass; the scan case exits 1 with `FAIL no_test_writes_a_system_directory_into_a_path:` lines naming only `tests/host-launch.test.sh`, `tests/home-launch.test.sh`, `tests/codeo-help.test.sh`, `tests/completion.test.sh`, `tests/serve.test.sh`, `tests/host.test.sh`, `tests/codeo-command.test.sh`, `tests/meta.test.sh`, `tests/fixtures/help-harness.sh` and `tests/sandbox.test.sh` (its guard case writes the literal). It goes green at Task 7.
- [ ] **Step 5: Commit** `tests/system-path.test.sh` — `test: add a guard against a system directory in a test PATH (Refs #308)`.

**Proof of done:** Step 4's output: both synthetic cases pass and the scan's `FAIL` lines name exactly the files above, no other.

### Task 3: The shared fixture; `tests/sandbox.test.sh` uses it

**Files:**
- Create: `tests/fixtures/system-mirror.sh`
- Modify: `tests/sandbox.test.sh` — remove `sandbox_hidden` and `sb_mirror` (lines 44-67), source the fixture and build `mirror` (line 69), change the cases at 1656 and 1668, remove `no_path_is_built_from_the_system_directories` (1677-1681) and its `cases` entry (1820), reword the comments at lines 5-6 and 44-45.

**Interfaces:**
- Produces: `system_hidden` (array, the names in Global Constraints); `system_mirror <dest> [<src-dir>...]` (creates `<dest>` and fills it with a symlink to every entry of each source directory whose name is not in `system_hidden`; no source given means `/usr/bin /bin`; the first directory that has a name wins; a link that fails is skipped). The file is sourced, never run, and is the one file that names the system directories.

- [ ] **Step 1: Write the failing change.** In `tests/sandbox.test.sh` rename the two uses of `sandbox_hidden` to `system_hidden` and the call `sb_mirror` to `system_mirror` in the case `sb_mirror_leaves_out_the_hidden_names` (rename it `system_mirror_leaves_out_the_hidden_names`, in its `cases` entry too).
- [ ] **Step 2: Run it to see it fail.**
  Run: `bash tests/sandbox.test.sh`
  Expected: aborts with `system_mirror: command not found` or `system_hidden: unbound variable`.
- [ ] **Step 3: Implement** the fixture (the old `sb_mirror` body, parameterised on `system_hidden`, with the default sources and a header saying why: a real tool in a system directory must not be found when a case deletes its stub). In `tests/sandbox.test.sh`: `# shellcheck source=fixtures/system-mirror.sh`, `source "$repo/tests/fixtures/system-mirror.sh"`, `mirror="$scratch/system"`, `system_mirror "$mirror"`; delete the old helper and the guard case. Reword the comments to say what the code does: the mirror leaves out "the names a case deletes or needs absent" (it stubs `git`, `gh`, `ssh`, `uname` and `date` too, and `git` is looked for and kept), and the header's "without the programs a case needs absent".
- [ ] **Step 4: Run it to see it pass.**
  Run: `bash tests/run.sh sandbox`
  Expected: `all cases passed`, exit 0.
- [ ] **Step 5: Commit** both files — `test: move the system mirror to a fixture and say what its hidden names are (Refs #308)`.

**Proof of done:** `bash tests/run.sh sandbox` ends `all cases passed`.

### Task 4: The shared help harness and the files that use it

**Files:**
- Modify: `tests/fixtures/help-harness.sh` (line 34; source the mirror fixture beside it, `h_mirror="$h_scratch/system"`), `tests/codeo-help.test.sh` (lines 44, 65, 69, 316, 317, 319), `tests/completion.test.sh` (line 39).

- [ ] **Step 1: Write the failing check.**
  Run: `bash tests/system-path.test.sh`
  Expected: the scan names `help-harness.sh`, `codeo-help.test.sh` and `completion.test.sh` among its hits.
- [ ] **Step 2: Implement.** In `help-harness.sh`: `source "$(dirname "${BASH_SOURCE[0]}")/system-mirror.sh"` with a `# shellcheck source=system-mirror.sh` line, `system_mirror "$h_scratch/system"` and `h_mirror=$h_scratch/system`, and `PATH="$h_dir/bin:$h_mirror"` in `h_run`. In the two test files replace each `…:/usr/bin:/bin` with `…:$h_mirror`. Update the harness header to say it builds `h_mirror`.
- [ ] **Step 3: Run the six files that source the harness.**
  Run: `for p in codeo-help completion env-docs manpage quickstart script-help; do bash tests/run.sh $p || exit 1; done`
  Expected: each ends `all cases passed`.
- [ ] **Step 4: Run the guard.**
  Run: `bash tests/system-path.test.sh`
  Expected: no hit names `help-harness.sh`, `codeo-help.test.sh` or `completion.test.sh`.
- [ ] **Step 5: Commit** — `test: keep host tools out of the help tests' PATH (Refs #308)`.

**Proof of done:** Step 3's six `all cases passed` lines and Step 4's output.

### Task 5: `home-launch`, `serve`, `host-launch`

**Files:**
- Modify: `tests/home-launch.test.sh` (lines 54, 151, 272, 506), `tests/serve.test.sh` (line 949), `tests/host-launch.test.sh` (lines 75, 265, 287, 291).

Each file sources the fixture after its `scratch` is made (`# shellcheck source=fixtures/system-mirror.sh`, `source "$repo/tests/fixtures/system-mirror.sh"`, `mirror="$scratch/system"`, `system_mirror "$mirror"`). `home-launch` and `serve` replace `…:/usr/bin:/bin` with `…:$mirror`. In `host-launch`, `sx_run` does the same; the stubs at 75 and 265 sit in quoted heredocs, so `hl_setup` and `sx_setup` write `printf '%s' "$mirror" >"$hl_dir/mirror"` (`$sx_dir/mirror`) and the stubs use `PATH=$(<"$d/mirror")`. The comment at line 287 is reworded without the literal.

- [ ] **Step 1: Write the failing check.**
  Run: `bash tests/system-path.test.sh`
  Expected: the scan names the three files.
- [ ] **Step 2: Implement** as above.
- [ ] **Step 3: Run the three files.**
  Run: `for p in home-launch serve host-launch; do bash tests/run.sh $p || exit 1; done`
  Expected: each ends `all cases passed`.
- [ ] **Step 4: Run the guard.**
  Run: `bash tests/system-path.test.sh`
  Expected: no hit names these three files.
- [ ] **Step 5: Commit** — `test: keep host tools out of the host, home and serve tests' PATH (Refs #308)`.

**Proof of done:** Step 3's three `all cases passed` lines and Step 4's output.

### Task 6: The tool lookups and `codeo-command`

**Files:**
- Modify: `tests/host.test.sh` (line 37), `tests/meta.test.sh` (line 252), `tests/codeo-command.test.sh` (lines 41, 1930, 2013).

Each sources the fixture and builds `mirror` as in Task 5. The three lookups become `p=$(PATH="$mirror" command -v "$t" 2>/dev/null) || continue`; `1930` becomes `PATH="$cm_dir/bin:$cm_dir/sys:$mirror"`; `2013` becomes `PATH="$mirror"`. The reason the lookups were safe (a fixed list of plain tool names that never includes a host-only `sbx`, `docker` or `code`) goes in a one-line comment at each.

- [ ] **Step 1: Write the failing check.**
  Run: `bash tests/system-path.test.sh`
  Expected: the scan names the three files.
- [ ] **Step 2: Implement** as above.
- [ ] **Step 3: Run the three files.**
  Run: `for p in host.test meta.test codeo-command; do bash tests/run.sh $p || exit 1; done`
  Expected: each ends `all cases passed`. (`host.test` is the pattern for `tests/host.test.sh` alone; `meta.test` for `meta.test.sh`.)
- [ ] **Step 4: Run the guard.**
  Run: `bash tests/system-path.test.sh`
  Expected: `all cases passed`, exit 0 — no hit remains anywhere.
- [ ] **Step 5: Commit** — `test: build the tool lookups and the codeo-command PATH from the mirror (Refs #308)`.

**Proof of done:** Step 3's three `all cases passed` lines and Step 4's `all cases passed`.

### Task 7: Documentation and changelog

**Files:**
- Modify: `CONTRIBUTING.md` (Tests section: the paragraph on `tests/sandbox.test.sh`'s mirror, line 39, and the `path-without.sh` paragraph, line 35, which gains a pointer)
- Create: `changelog.d/308.md`

- [ ] **Step 1: `CONTRIBUTING.md`.** Replace the mirror paragraph with: no test writes a system directory (`/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`, `/usr/local/bin`, `/opt/homebrew/bin`) into a `PATH`, alone or as one element, and `tests/system-path.test.sh` fails a line that does; a case that needs the system's tools builds `PATH="$stubs:$mirror"` from `system_mirror` in `tests/fixtures/system-mirror.sh`, a directory of links to everything in `/usr/bin` and `/bin` except the `system_hidden` names (`sbx`, `sbx.exe`, `git.exe`, `code`, `docker`, `xcode-select`, `ssh.exe`, `cmd.exe`), so a program installed on the machine cannot change a result; a case that needs another program absent appends its name to `system_hidden` before it calls `system_mirror`. The `path-without.sh` paragraph keeps its text and says it is the form for a program the caller's own PATH supplies.
- [ ] **Step 2: `changelog.d/308.md`** — header line `Safe to bump mid-workflow: yes`, a blank line, then bullets: the tests no longer find a real `sbx`, `docker` or `code` in `/usr/bin` when they build a PATH, through `tests/fixtures/system-mirror.sh` (#308); `tests/system-path.test.sh` fails a test that writes a system directory into a PATH (#308).
- [ ] **Step 3: Run the checks.**
  Run: `bash tests/run.sh changelog`
  Expected: `all cases passed`.
  Run: `bash tools/changelog.sh cat`
  Expected: prints the #308 bullets.
- [ ] **Step 4: Commit** both files — `docs: say how the tests keep host tools out of their PATH (Refs #308)`.

**Proof of done:** the two commands in Step 3 give the results above, and `grep -c 'system_mirror' CONTRIBUTING.md` prints at least `1`.

### Task 8: Prove it on a host with a real tool in `/usr/bin`

**Files:** none. Runs in this session's shell with `sudo`; the results go in `implement.md`, not in a committed file.

- [ ] **Step 1: Placeholders in** — Task 1 Step 1's command.
- [ ] **Step 2: The ten files and the guard.**
  Run: `for p in sandbox codeo-help completion env-docs manpage quickstart script-help home-launch serve host-launch host.test meta.test codeo-command system-path; do bash tests/run.sh $p || echo "FAILED $p"; done; sudo rm -f /usr/bin/sbx /usr/bin/docker /usr/bin/code`
  Expected: no `FAILED` line and no `HOST-TOOL-REACHED` anywhere in the output (criterion 1: every one of the eight files passes, or is listed with the reason it cannot be affected — here, the three lookups, which name no host-only tool).
- [ ] **Step 3: The full suite with placeholders in, then out.** Repeat Task 1 Steps 1-2 with the change in place.
  Expected: ends `all cases passed` apart from files that already failed in Task 1 for another reason and `tests/init.test.sh` (#307); those are listed in `implement.md`, not fixed here (criterion 5).
- [ ] **Step 4: Placeholders gone.**
  Run: `ls /usr/bin/sbx /usr/bin/docker /usr/bin/code`
  Expected: three `No such file or directory`.
- [ ] **Step 5: Under load** (CONTRIBUTING's rule for a test whose runtime changes; the mirror adds about 500 links per file).
  Run: `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh`
  Expected: ends `all cases passed` (apart from #307).

**Proof of done:** Steps 2-5 give the results above; they are recorded in `implement.md`.
