# Close the #239 and #243 Code and Test QC Leftovers Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix four small defects left open by #239 and #243: a WSL2 `lan_ip` is labelled the VM's even under mirrored networking, `/codeo:meta` prints a late record's heading and its `Captured after creation` line with no blank line between them, `tests/live-signal.test.sh` asserts exit codes from a stale `rc`, and the "`install` enables the first" half of the `session-start.sh` comment is untested.

**Architecture:** Four independent fixes, each test-first. (1) `fact_lan` asks `wslinfo --networking-mode` (shipped with the WSL releases that introduced mirrored mode) and drops the `(WSL2 VM, <distro>)` note only when it prints exactly `mirrored`; a missing, failing or any other answer keeps the note. (2) `scripts/meta.sh` prints an empty line after the late-record heading. (3) `run_settings` in the live-signal test hands its exit out of the subshell, and each case reads that. (4) Criterion 5 is already met on `main` and needs no work.

**Tech Stack:** Bash, the shell suite under `tests/` (`bash tests/run.sh`).

**Spec:** `.codeo/256/init.md` and `.codeo/256/plan.md` (Q1-Q2). No separate reference doc.

## Global Constraints

- **Template equals own copy.** `.devcontainer/codeo-host.sh` and `templates/containers/.devcontainer/codeo-host.sh` stay byte-identical; Task 1 changes both, and `bash tests/run.sh` checks it.
- **Mirrored is read, never guessed.** The note is dropped only when `wslinfo --networking-mode` exits 0 and prints exactly `mirrored`. Reading the Windows `.wslconfig` through `/mnt/c` was rejected: it needs the profile path, fails with automount off, and holds the mode asked for, not the one in effect.
- **Not verified on WSL.** No WSL exists in this container. The tests stub `wslinfo`; they prove what the script does with each answer, not that a real WSL prints `mirrored`. The pull request says so (Q2).
- **Out of scope.** `lan_note` at `.devcontainer/codeo-host.sh:207` (`host_memory`, the VM's in both modes), any other `fact_*`, and #257's wording.
- **Documentation.** The three READMEs say the mirrored address is the Windows machine's "(not checked)"; after Task 1 they say the mode is read with `wslinfo`. Task 4 writes it. `docs/` has no page that moves. This repository has no `wiki` module, no invariants document and no shared environment, so no task carries a lease marker.
- **Criterion 5 is met on `main`.** `tests/install.test.sh:550` (`t_two_superpowers_entries_first_disabled_enables_the_first`, listed at `:1723`) seeds `superpowers@a` disabled and `superpowers@b` enabled and expects `plugin enable superpowers@a --scope user`. No task touches it; `/codeo:qc` maps the criterion to it.

## File Structure

| File | Change |
|---|---|
| `.devcontainer/codeo-host.sh`, `templates/containers/.devcontainer/codeo-host.sh` | `wsl_mirrored` helper; `fact_lan` line 363 uses it |
| `tests/host.test.sh` | NAT keeps the note, mirrored drops it, a failing or odd `wslinfo` keeps it |
| `scripts/meta.sh` | blank line after the late-record heading |
| `tests/meta.test.sh` | late-record line positions |
| `tests/live-signal.test.sh` | `run_settings` returns its exit; four cases read it |
| `README.md`, `.devcontainer/README.md`, `.sbx/README.md` | mirrored sentence |
| `changelog.d/256.md` | the entry |

## Tasks

### Task 1: `fact_lan` reads the networking mode

**Files:** `.devcontainer/codeo-host.sh`, `templates/containers/.devcontainer/codeo-host.sh`, `tests/host.test.sh`

- [ ] **Step 1: Failing test.** In `tests/host.test.sh` add `t_wsl2_mirrored_networking_drops_the_vm_note_from_the_address`, listed in the `cases=( … )` array after `t_wsl2_address_and_memory_carry_the_vm_caveat`. Reuse that case's setup (`hs_setup`, `hs_stub ip`, WSL2 `uname_r`, `ip_route` giving `src 172.20.0.5`, `HS_ENV="WSL_DISTRO_NAME=Ubuntu"`) and add `hs_stub wslinfo`. Four captures:
  - `hs_out wslinfo mirrored` → `want 'lan_ip=172.20.0.5'` and `want 'host_memory=16 GiB (WSL2 VM, Ubuntu)'` (the memory note stays: the VM's in both modes);
  - `hs_out wslinfo nat` → `want 'lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)'`;
  - `mirrored` with `hs_rc wslinfo 1` → the note stays (a failing probe is not an answer);
  - `hs_none wslinfo` (the command is absent) → the note stays.
  The existing case, which has no `wslinfo`, keeps passing and is the "older WSL" case.
- [ ] **Step 2: See it fail.** `bash tests/host.test.sh` — expected: `FAIL wsl2_mirrored_networking_drops_the_vm_note_from_the_address` on the mirrored capture (the line reads `lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)`).
- [ ] **Step 3: Code.** After `wsl_version` add:
  ```bash
  # wsl_mirrored: succeeds when WSL reports mirrored networking, where the address is the Windows
  # machine's. Only an exact "mirrored" from a wslinfo that exits 0 counts; a missing wslinfo (an older
  # WSL cannot be mirrored), a failing one or any other mode leaves the VM note on.
  wsl_mirrored() {
      local out
      command -v wslinfo >/dev/null 2>&1 || return 1
      out=$(wslinfo --networking-mode 2>/dev/null) || return 1
      [[ $(clean "$out") == mirrored ]]
  }
  ```
  and change line 363 to `[[ $(wsl_version) != 2 ]] || wsl_mirrored || lan_note "WSL2 VM, $WSL_DISTRO_NAME"`. Leave line 207 alone. Apply the identical edit to the template copy (`cp .devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-host.sh`).
- [ ] **Step 4: Proof of done.** `bash tests/host.test.sh` ends `all cases passed`, and `diff .devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-host.sh` prints nothing. (`shell` has no single-test filter, so the proof is the test file, then Task 5's full run.)

### Task 2: A late `/codeo:meta` record has a blank line under its heading

**Files:** `scripts/meta.sh`, `tests/meta.test.sh`

- [ ] **Step 1: Failing test.** In `late_record_says_captured_after_creation` (`tests/meta.test.sh:93`) change the late-record assertions to: line 2 empty, line 3 starts `Captured after creation: yes — `, line 4 empty, table lines still 14. The timely-record half stays as it is.
- [ ] **Step 2: See it fail.** `bash tests/meta.test.sh` — expected: `FAIL late_record_says_captured_after_creation: line 2 of a late record is not empty: 'Captured after creation: yes — …'`.
- [ ] **Step 3: Code.** In `scripts/meta.sh` after the heading `if/else` (line 83) add `[[ $after == yes ]] && echo` before the `Captured after creation` line, so a late record prints heading, empty line, the line, empty line, table. The timely record is unchanged.
- [ ] **Step 4: Proof of done.** `bash tests/meta.test.sh` ends `all cases passed`; `bash tests/meta-skill.test.sh` also passes (it pins the `WSL2` string and the meta skill's text).

### Task 3: The live-signal test's exit assertions read their own case

**Files:** `tests/live-signal.test.sh`

- [ ] **Step 1: Failing check.** `run_settings` (`:304`) runs inside `( … )` at `:316`, `:324`, `:333` and `:363`, so `rc` set inside it never reaches the `assert_eq "exit" 0 "$rc"` that follows. Prove it first: change the command in the `:333` case (the `CODEO_GITHUB_LOGIN=carol` one) so it exits non-zero (for example `GH_STUB_USER=FAIL` plus a settings command that ends `; exit 3`), run `bash tests/live-signal.test.sh`, and see the case still pass. That is the defect.
- [ ] **Step 2: Code.** Have `run_settings` write the status to `"$scratch_root/rc"` as its last act, from inside the subshell, and make each of the four call sites follow its `( … )` with `rc=$(cat "$scratch_root/rc")` before the assertion. Revert the Step 1 edit.
- [ ] **Step 3: Proof of done.** Re-apply the Step 1 non-zero edit: `bash tests/live-signal.test.sh` now prints `FAIL …: exit` for that case. Revert it: `bash tests/live-signal.test.sh` ends `all cases passed`.

### Task 4: Documentation and changelog

**Files:** `README.md` (the host-record paragraph, ~line 304), `.devcontainer/README.md` (~line 230), `.sbx/README.md` (~line 171), `changelog.d/256.md`

- [ ] **Step 1: The three READMEs.** In each, replace "under `networkingMode=mirrored` the address is the Windows machine's (not checked)" with: the address reads `(WSL2 VM, <distro>)` unless `wslinfo --networking-mode` prints `mirrored`, where the address is the Windows machine's and reads plain; the memory caveat holds in both modes. Keep the string `WSL2` and make no other edit (#257 owns the rest).
- [ ] **Step 2: Changelog.** `changelog.d/256.md`: header lines `Config schema: none`, `Shared state: none`, `Safe to bump mid-workflow: yes` (follow `tools/changelog.sh`'s format; read `changelog.d/197.md` for the shape), then one bullet per fix, ending `(#256)`.
- [ ] **Step 3: Proof of done.** `bash tests/changelog.test.sh` and `bash tests/readme.test.sh` pass, and `grep -c 'not checked' README.md .devcontainer/README.md .sbx/README.md` prints `0` for each file's mirrored sentence (`.devcontainer/README.md` has no other use).

### Task 5: Whole suite

- [ ] **Step 1:** `bash tests/run.sh` ends `all cases passed`, including the template-equals-own-copy check. Walk acceptance criteria 1-5 against the evidence: 1 `tests/host.test.sh`, 2 this run, 3 `tests/meta.test.sh`, 4 Task 3 Step 3, 5 `tests/install.test.sh:550`.
- [ ] **Step 2:** The pull request says the `wslinfo` read was tested against a stub only, not on a real WSL2 machine.
