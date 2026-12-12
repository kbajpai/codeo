# Make the core scripts and release tooling run on stock macOS Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `scripts/inflight.sh`, `scripts/intake.sh`, `scripts/qc-verdict.sh`, `scripts/dossier-check.sh` and `tools/release.sh` stop depending on GNU `date -d`, `sed ...//I`, `sed -i` and a bare `sha256sum`, and their five test files run on macOS as well (issue #365).

**Architecture:** One small sourced library, `lib/time.sh`, turns ISO times, calendar dates and epoch seconds into each other with `jq` (`fromdateiso8601` / `todateiso8601`), as `lib/clock.jq` already does, and `inflight.sh` and `intake.sh` call it in place of nine `date -d` calls. The case-insensitive label strip is written with explicit `[Vv]` classes instead of the `I` flag, and `inflight.sh:209` (outside the issue's list, Q2a) gets the same edit. `tools/release.sh` edits files through a temp file and `mv`, and hashes through one helper that picks `sha256sum` or `shasum -a 256`, as `lib/container-stamp.sh` and `scripts/wiki.sh` do. The tests move to a shared helper file, and a new guard test proves the result two ways: a scan for the GNU forms, and a run of the five covered test files with a `date` and a `sed` on `PATH` that refuse the GNU flags and with `sha256sum` hidden.

**Tech Stack:** bash 4.3+, `jq`, `shellcheck`, the repo's `tests/*.test.sh` harness (`bash tests/run.sh [pattern]`).

**Spec:** none. The decision record is the issue and `.codeo/365/plan.md` (Q1-Q3).

## Global Constraints

- **Bash stays 4.3+.** The scripts already need it (`dossier-check.sh` uses `${text,,}`; README says "bash 4.3 or later"). "Stock macOS" here means the BSD `date`, `sed`, `xargs` and `shasum` with bash 4+ and `jq` installed, not `/bin/bash` 3.2. Nothing is lowered to 3.2.
- **`jq` becomes a requirement of `scripts/intake.sh`.** Every other script and the README already require it; no doc page needs a change for that.
- **Behaviour is identical.** `valid_date` accepts exactly what GNU `date -d` accepted for `YYYY-MM-DD`: `2026-02-30` is refused (`jq` would roll it to 2 March, so `lib/time.sh` checks by round trip). The verdict-label strip accepts and rejects the same spans as before, in any letter case.
- **Out of scope, as the issue says:** `timeout`/`gtimeout`, a macOS CI runner, `tests/fixtures/agy/capture.sh`. Also left alone, by Q2: `scripts/intake.sh:324`'s `date +%s%N` (BSD prints a literal `N` in a nonce that still holds the PID and `$RANDOM`; nothing fails) and `tools/pins.sh` (to be filed as its own issue after this plan is approved, through `/codeo:issue`).
- **No invariants document is configured** (`.invariants` is absent), so there is nothing to check the plan against.
- **No environment tasks.** No `environment.resource` is configured, so no task carries `Needs lease:`; every task is proved in this checkout.
- **Proof of done.** The `shell` suite has no `filter`, so a task's proof is the suite's runner narrowed by a name pattern, `bash tests/run.sh <pattern>` (the suite's `test` command with its documented pattern argument), and the last task runs the whole `bash tests/run.sh`. `build` is `true`.
- **Documentation moved: none.** No page under `docs/` describes these GNU dependencies, and the README already states bash 4.3 and `jq`. The change is recorded in `changelog.d/365.md` (Task 8). There is no wiki module.
- **A real Mac run closes what the container cannot prove.** Nothing here runs BSD `date`, `sed` or `shasum`; Task 9 is the engineer's run on their Mac (zsh, bash 5, `jq`).


## File Structure

| File | Change |
|---|---|
| `lib/time.sh` (new) | `time_epoch_of_iso`, `time_epoch_of_date`, `time_iso_of_epoch`, `time_valid_date`, all through `jq`. |
| `scripts/inflight.sh` | `valid_date`, `days_since` use `lib/time.sh`; line 209's `//I` replaced. |
| `scripts/intake.sh` | the seven `date -d` calls (468, 874, 901, 914, 1240 twice, 1252) use `lib/time.sh`. |
| `scripts/qc-verdict.sh`, `scripts/dossier-check.sh` | `//I` replaced by explicit classes. |
| `tools/release.sh` | two `sed -i` become temp-file edits; one `sha256` helper replaces four `sha256sum` uses and the tool check. |
| `tests/portable-helpers.sh` (new) | sourced by tests, not run by `run.sh`: `iso_in <seconds>`, `iso_epoch <iso>`, `edit_in_place`, `sha256_of`. |
| `tests/portable-time.test.sh` (new) | cases for `lib/time.sh`. |
| `tests/gnu-free.test.sh` (new) | the scan and the stubbed-PATH run of the five covered test files. |
| `tests/mac-check.sh` (new) | one command for the engineer's Mac run; not a `*.test.sh`. |
| `tests/intake-lease.test.sh`, `tests/release.test.sh`, `tests/dossier-check.test.sh` | GNU `date -d`, `sed -i`, `sha256sum` calls moved to the helpers. `tests/inflight.test.sh` and `tests/qc-verdict.test.sh` have none. |
| `changelog.d/365.md` (new) | the changelog fragment. |

```mermaid
flowchart LR
    T1[T1 helpers + red guard] --> T2[T2 lib/time.sh]
    T2 --> T3[T3 inflight.sh]
    T2 --> T4[T4 intake.sh + its tests]
    T1 --> T5[T5 qc-verdict, dossier-check]
    T1 --> T6[T6 release.sh + its tests]
    T3 & T4 & T5 & T6 --> T7[T7 guard goes green, full suite]
    T7 --> T8[T8 changelog] --> T9[T9 Mac run]
```

---

### Task 1: Test helpers and the guard test, red first

**Files:** create `tests/portable-helpers.sh`, `tests/gnu-free.test.sh`.

- [ ] **Step 1: Write `tests/portable-helpers.sh`.** Functions, none using GNU flags: `iso_in <seconds>` (prints now plus the offset as `YYYY-MM-DDTHH:MM:SSZ`, by `jq -nr --argjson o "$1" '(now + $o) | floor | todate'`); `iso_epoch <iso>` (`jq -nr --arg t "$1" '$t | fromdateiso8601'`); `edit_in_place [-E] <sed script> <file>` (`sed ... file > file.tmp && mv file.tmp file`, keeping the file mode); `sha256_of <file>` (prints the bare hash through `sha256sum` or, when absent, `shasum -a 256`).
- [ ] **Step 2: Write `tests/gnu-free.test.sh` with two cases.**
  - `scan_for_gnu_forms`: for `scripts/inflight.sh`, `scripts/intake.sh`, `scripts/qc-verdict.sh`, `scripts/dossier-check.sh`, `tools/release.sh` (comments and blank lines removed), fail once per line matching `date (-u )?-d`, `//I`, `sed -i` or `sed -E -i`, or `sha256sum` outside the one helper in `tools/release.sh`; and over the five test files, fail on `date -d`, `date -u -d` and `sed -i`. Name the file and line in each failure.
  - `covered_tests_pass_without_gnu_tools`: build a directory of stubs: a `date` that exits 1 with `date: illegal option -- d` when any argument is `-d`, otherwise runs the real `date` by absolute path; a `sed` that exits 1 when an argument is `-i`, begins with `-i`, or a script argument ends in `/I`, otherwise runs the real `sed`; and a `bin` of symlinks to every other tool on `PATH` except `sha256sum`, plus a `shasum` stub that runs the real `sha256sum` by absolute path. Run `bash tests/<name>.test.sh` for `inflight`, `intake-lease`, `qc-verdict`, `dossier-check`, `release` with `PATH` set to the stub directory then the symlink directory only, and fail naming each file that exits non-zero.
- [ ] **Step 3: Run it and see it fail.** Proof: `bash tests/gnu-free.test.sh` exits 1 and prints `FAIL scan_for_gnu_forms:` lines for `scripts/inflight.sh`, `scripts/intake.sh`, `scripts/qc-verdict.sh`, `scripts/dossier-check.sh`, `tools/release.sh` and the three converted-later test files, and `FAIL covered_tests_pass_without_gnu_tools:` lines for the files that use the GNU forms. It goes green in Task 7; each later task makes fewer of its lines appear.

### Task 2: `lib/time.sh`

**Files:** create `lib/time.sh`, `tests/portable-time.test.sh`.

- [ ] **Step 1: Write the failing test first** (`tests/portable-time.test.sh`, sourcing `lib/time.sh`): `time_epoch_of_iso 2026-12-12T00:00:00Z` prints `1797033600`; `time_iso_of_epoch 1797033600` prints `2026-12-12T00:00:00Z`; `time_epoch_of_date 2024-02-29` succeeds (leap day), and `2026-02-30`, `2026-13-01`, `2026-1-1`, `''`, `12/12/2026` and `2026-02-30T00:00:00Z` as a date all fail with no output; `time_valid_date` returns 0 only for those that parse; an ISO string with a bad shape fails without calling `jq` on it. Run it and see it fail because `lib/time.sh` does not exist. Proof: `bash tests/run.sh portable-time` exits 1 with `lib/time.sh: No such file`.
- [ ] **Step 2: Write `lib/time.sh`.** `time_epoch_of_iso <YYYY-MM-DDTHH:MM:SSZ>` checks the shape with a bash regex, then `jq -nr --arg t "$1" '$t | fromdateiso8601'`; `time_epoch_of_date <YYYY-MM-DD>` appends `T00:00:00Z`, takes the epoch, prints it back with `todateiso8601`, and fails unless the print equals the input (the round trip that refuses `2026-02-30`); `time_iso_of_epoch <n>` is `jq -nr --argjson n "$1" '$n | todateiso8601'` after checking `n` is digits; `time_valid_date` is `time_epoch_of_date` with output discarded. No `date` call anywhere. A header comment says it is the portable replacement for `date -u -d` and the same approach as `lib/clock.jq`.
- [ ] **Step 3: Proof.** `bash tests/run.sh portable-time` exits 0 and prints `all cases passed`; `shellcheck lib/time.sh tests/portable-time.test.sh` prints nothing.

### Task 3: `scripts/inflight.sh`

**Files:** modify `scripts/inflight.sh`. Tests already exist: `tests/inflight.test.sh`.

- [ ] **Step 1: Write the failing cases** in `tests/inflight.test.sh`, next to the existing `touched:` cases: (a) a stub `date` that refuses `-d` is first on `PATH` and a workflow with a dossier `Updated` row still prints its `touched:` line and the same `N days ago`; (b) a `qc.md` whose `**VERDICT: Clear**` span is upper-case still prints the `verdict:` line, and with the stub `sed` that refuses `/I` the script does not abort; (c) `Updated | 2026-02-30 |` is still skipped, not fatal. Proof: `bash tests/run.sh inflight` fails on (a) and (b) with the missing `touched:` line and the BSD-style `sed` error.
- [ ] **Step 2: Implement.** Source `lib/time.sh` beside `lib/env.sh` (line 62). `valid_date` becomes `[[ $1 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && time_valid_date "$1"`. `days_since` takes both epochs with `time_epoch_of_date` and keeps the clamp at 0 and the `CODEO_TODAY` override (`date +%F` stays: it is POSIX). Line 209's `sed` becomes `s/^[[:space:]]*([Vv][Ee][Rr][Dd][Ii][Cc][Tt]|[Rr][Oo][Uu][Tt][Ii][Nn][Gg])( [Tt][Hh][Ee][Nn])?:[[:space:]]*//` with the other two expressions unchanged.
- [ ] **Step 3: Proof.** `bash tests/run.sh inflight` exits 0 with `all cases passed`; `shellcheck scripts/inflight.sh` prints nothing; `grep -nE 'date (-u )?-d|//I' scripts/inflight.sh` prints nothing and exits 1.

### Task 4: `scripts/intake.sh` and `tests/intake-lease.test.sh`

**Files:** modify `scripts/intake.sh`, `tests/intake-lease.test.sh`.

- [ ] **Step 1: Convert the test file first, with the helpers** (`source tests/portable-helpers.sh`): the six `date -u -d '<N> ago|<N>'` timestamps (lines 981, 1043, 1044, 1150, 1510, 2383) become `iso_in -60`, `-120`, `-60`, `-7200`, `31536000`, `86400`; line 2390's `date -u -d "$until_iso" +%s` becomes `iso_epoch "$until_iso"`; the `date` stub at line 1086 stops calling `$real_date -u -d 'today 00:00'` and computes `$(( $($real_date -u +%s) / 86400 * 86400 + 1800 ))`; the six `sed -i` calls (98, 952, 1437, 1592, 2046, 2354) become `edit_in_place`. Proof: `bash tests/run.sh intake-lease` still exits 0 (the scripts are unchanged yet, and the converted tests pass on GNU too), and `grep -nE 'date (-u )?-d|sed -i' tests/intake-lease.test.sh` prints nothing.
- [ ] **Step 2: Write the failing case** in `tests/intake-lease.test.sh`: run `lease take`, `lease wait`, a queue refusal that names an end time, and a stale-lease `lease steal` with the `date`-refusing stub from `tests/gnu-free.test.sh` first on `PATH`, and assert the same exits and the same `until <ISO>` / `last showed a sign of life at <ISO>` text as the unstubbed run. Proof: `bash tests/run.sh intake-lease` fails on the new case with `date: illegal option -- d`.
- [ ] **Step 3: Implement.** Source `lib/time.sh`. Replace each call: line 468 `t=$(date -u -d "$since" +%s 2>/dev/null)` with `t=$(time_epoch_of_iso "$since" 2>/dev/null)`; line 874 likewise; lines 901, 914, 1240 (both), 1252 `date -u -d "@N" +%Y-%m-%dT%H:%M:%SZ` with `time_iso_of_epoch N`; delete the `# GNU date (-d) only.` comment at line 873. `date -u +%s` and `date -u +%Y-%m-%dT%H:%M:%SZ` (current time) stay, as POSIX. Add `jq` to the script's header note on what it needs.
- [ ] **Step 4: Proof.** `bash tests/run.sh intake` exits 0 (it matches `intake.test.sh` and `intake-lease.test.sh`); `shellcheck scripts/intake.sh tests/intake-lease.test.sh` prints nothing; `grep -nE 'date (-u )?-d' scripts/intake.sh` prints nothing.

### Task 5: `scripts/qc-verdict.sh`, `scripts/dossier-check.sh` and `tests/dossier-check.test.sh`

**Files:** modify `scripts/qc-verdict.sh`, `scripts/dossier-check.sh`, `tests/dossier-check.test.sh`, `tests/qc-verdict.test.sh`.

- [ ] **Step 1: Convert the one `sed -i 's/$/\r/'` (dossier-check.test.sh:169)** to `edit_in_place 's/$/\r/'`. Note: `\r` in a BSD `sed` replacement is a literal `r`, so the helper writes the CR with `printf '\r'` and a bash variable instead; the case that checks CRLF forms must still see CR bytes (proof below counts them).
- [ ] **Step 2: Write the failing cases** in both test files, using the existing verdict fixtures: the label in `**VERDICT: Clear**`, `**Verdict: CLEAR.**`, `**ROUTING THEN: clear**`, `**routing then: Clear**` is accepted exactly as `**Verdict: Clear**` is; `**Verdict: not clear**`, `**Verdict: clearly …**` and `**Verdict: back to /codeo:implement**` are rejected exactly as before; and each runs with the `/I`-refusing `sed` stub first on `PATH`. Proof: `bash tests/run.sh qc-verdict` and `bash tests/run.sh dossier-check` fail the stubbed cases with `sed: ... bad flag in substitute command: 'I'`.
- [ ] **Step 3: Implement.** In `qc-verdict.sh:117` and `dossier-check.sh:439` replace `s/^[[:space:]]*(verdict|routing)( then)?:[[:space:]]*//I` with the explicit-class form from Task 3 (same text in all three scripts; add the comment `# no sed I flag: BSD sed rejects it`). The `grep -i -E` calls stay: `grep -i` is portable.
- [ ] **Step 4: Proof.** `bash tests/run.sh qc-verdict` and `bash tests/run.sh dossier-check` exit 0; `shellcheck scripts/qc-verdict.sh scripts/dossier-check.sh tests/dossier-check.test.sh` prints nothing; `grep -n '//I' scripts/qc-verdict.sh scripts/dossier-check.sh scripts/inflight.sh` prints nothing; `od -c` of the fixture the CRLF case writes still shows `\r`.

### Task 6: `tools/release.sh` and `tests/release.test.sh`

**Files:** modify `tools/release.sh`, `tests/release.test.sh`.

- [ ] **Step 1: Convert the test file with the helpers:** the `sed -i` calls at 129, 187, 626, 686 become `edit_in_place`; line 646's `sed -i '/  install.sh$/d'` likewise; line 158's `0,/re/s//…/` (GNU-only first-match address) becomes an `awk` that inserts the duplicate key line before the first match; line 309's `1i` becomes `{ printf '%s\n' '.\" stamp line'; cat "$f"; } > "$f.tmp" && mv "$f.tmp" "$f"`; the `sha256sum` calls at 476, 487, 490, 504, 655 become `sha256_of` and, for the two `-c --quiet` checks, a loop that compares each listed hash with `sha256_of`. Proof: `bash tests/run.sh release` exits 0 and `grep -nE 'sed -i|sha256sum' tests/release.test.sh` prints nothing.
- [ ] **Step 2: Write the failing cases** in `tests/release.test.sh`: `publish`'s tool check, `write_sums` and `check_sums` run with `sha256sum` hidden and only a `shasum` on `PATH` give the same `SHA256SUMS` bytes and the same accept/reject results (a changed file is refused) as with `sha256sum`; and `prepare` run with the `-i`-refusing `sed` stub still moves the version and `.TH` lines. Proof: `bash tests/run.sh release` fails these cases with `sha256sum` and `sed: -i` errors.
- [ ] **Step 3: Implement.** Add `sha256_of_stdin` and `sha256_of <file>` (try `sha256sum`, else `shasum -a 256`, die naming both when neither exists), used at 165 (`xargs`: loop over the sorted list calling `sha256_of`, writing `<hash>  <path>` lines in `sha256sum`'s format), 176 (compare each listed hash with `sha256_of "$dir/$path"` instead of `sha256sum -c`; same refusal text), 351 and in the tool check at 273, which now requires `sha256sum` or `shasum`. Lines 151-152 become `sed -E "…" "$tpl_script" > "$tpl_script.new" && mv "$tpl_script.new" "$tpl_script"` with the same expressions, and keep the `read_versions` read-back that proves they stuck.
- [ ] **Step 4: Proof.** `bash tests/run.sh release` exits 0; `shellcheck tools/release.sh tests/release.test.sh` prints nothing; `grep -nE 'sed -i|sha256sum' tools/release.sh` prints only lines inside the `sha256_of` helper.

### Task 7: The guard goes green and the whole suite passes

**Files:** none new except `tests/mac-check.sh`.

- [ ] **Step 1: Write `tests/mac-check.sh`:** prints `uname -sm`, `bash --version | head -1`, `jq --version`, then runs `bash tests/run.sh gnu-free`, `inflight`, `intake`, `qc-verdict`, `dossier-check`, `release`, `portable-time` one after another, prints one `mac-check: <pattern> ok|FAILED` line each, and exits non-zero if any failed. It uses no GNU flag itself.
- [ ] **Step 2: Proof.** `bash tests/run.sh gnu-free` exits 0 with `all cases passed` (both cases green: no GNU form in the five scripts or the five tests, and the five test files pass with the stubbed `date` and `sed` and `sha256sum` hidden); `bash tests/run.sh` exits 0; `shellcheck lib/time.sh scripts/inflight.sh scripts/intake.sh scripts/qc-verdict.sh scripts/dossier-check.sh tools/release.sh tests/portable-helpers.sh tests/portable-time.test.sh tests/gnu-free.test.sh tests/mac-check.sh tests/intake-lease.test.sh tests/release.test.sh tests/dossier-check.test.sh` prints nothing.

### Task 8: Changelog fragment

**Files:** create `changelog.d/365.md`. No documentation page moves (Global Constraints).

- [ ] **Step 1: Write it** in the form of `changelog.d/371.md`: `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, then one bullet: the five scripts and their tests no longer need GNU `date -d`, `sed` `I` or `-i`, or `sha256sum` (macOS runs them with `jq` and `shasum`), and `scripts/intake.sh` now needs `jq` (#365).
- [ ] **Step 2: Proof.** `bash tests/run.sh changelog` exits 0 with `all cases passed`.

### Task 9: Run it on the Mac

Runs on: the engineer's host

**Files:** none.

- [ ] **Step 1: In a clone of this branch on the Mac, type this one command** (it is the same in zsh and bash; bash 5 and `jq` must be on `PATH`):

```
bash tests/mac-check.sh
```

- [ ] **Step 2: Proof.** The output ends with seven `mac-check: <pattern> ok` lines and the exit status is 0 (`echo $?` prints `0`). Paste the output into the dossier's Notes. A `FAILED` line names the suite; send it back to `/codeo:implement` with the line and the first failing message. This task is the only evidence from a real BSD userland; if it is skipped, `/codeo:qc` records that no BSD run was made.
