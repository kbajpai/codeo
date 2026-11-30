# Show /codeo:meta's host record and /codeo:doctor's checks as Markdown tables Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `scripts/meta.sh` prints the host record as a `Fact | Value | Likely stale` Markdown table, and `scripts/doctor.sh --markdown` prints the checks as a `Check | Status | Detail` table with ✅/❌, with the plain `ok|fail` lines unchanged without the flag.

**Architecture:** One new helper, `lib/mdcell.sh`, makes a value safe to sit in a table cell. `meta.sh` always prints the table (its only reader is the skill). `doctor.sh` collects rows in `report()` and prints the table at the end only under `--markdown`, so `scripts/codeo-init.sh` and the tests that read `ok|fail` lines see no change. Display only: `~/.codeo-host` is untouched.

**Tech Stack:** bash, the `shell` suite (`bash tests/run.sh`), Markdown docs.

**Spec:** `.codeo/243/init.md` (issue restated, acceptance criteria) and `.codeo/243/plan.md` (Q1 `Captured` is a row; Q2 marker is `⚠️`; Q3 escape `|` and `\` only). No separate reference doc: nothing here is a standing architectural decision.

## Decisions

| Choice | Picked | Rejected |
|---|---|---|
| Where `doctor` gets the table | `--markdown` flag; plain lines stay the default | Table by default (breaks `codeo-init.sh:263`, `tests/containers.test.sh`, `tests/init.test.sh`); `--plain` for the wizard (touches every reader) |
| Shared escaping | New `lib/mdcell.sh`, sourced by both scripts | Inline copy in each script (two places to fix); `lib/env.sh` (pulls git/config logic into `meta.sh`, which must run in an empty directory with no repository) |
| Cell escaping (Q3) | `\` → `\\`, `\|` for `\|`, CR/LF → one space | Escape every Markdown character (noisy raw output); code spans (whole column looks like code) |
| Stale marker (Q2) | `⚠️` in the row's third cell, empty otherwise | The word `yes` |
| `Captured` (Q1) | First of 13 table rows | A line above a 12-row table |
| Unknown flag on `doctor.sh` | Usage line on stderr, exit 2 | Keep ignoring arguments (a typo like `--markdwon` would silently print plain lines) |

## File Structure

| File | Change |
|---|---|
| `lib/mdcell.sh` | Create: `codeo_md_cell` |
| `tests/mdcell.test.sh` | Create: the helper's cases |
| `scripts/meta.sh` | Modify: table output, new note, header comment |
| `tests/meta.test.sh` | Modify: every `has 'Label: value'` becomes a row check; new cases |
| `scripts/doctor.sh` | Modify: `--markdown`, row collection, header comment |
| `tests/doctor.test.sh` | Modify: new cases; the existing plain-mode cases stay as they are |
| `skills/doctor/SKILL.md` | Modify: run with `--markdown` |
| `docs/skills.md` | Modify: `## doctor` and `## meta` sections |
| `README.md` | Modify: the host-record paragraph (line 298) and the first line of *Checks from /codeo:doctor* (line 570) |
| `.devcontainer/README.md` | Modify: line 256, `Recorded by:` becomes a row |
| `tests/meta-skill.test.sh` | Modify: the `Recorded by:` pin on `.devcontainer/README.md`; the table described in `docs/skills.md` |
| `changelog.d/243.md` | Create: the release fragment |

`skills/meta/SKILL.md` does not change: it still reports the script's output verbatim.

## Global Constraints

- **Invariants:** none configured (`.invariants` unset), so there is no document to check against.
- **No shared environment** (`.environment.resource` unset): no task carries `Needs lease:`. No task runs on the engineer's host, so none carries `Runs on:`.
- **Plain doctor output is frozen.** Without `--markdown`, `doctor.sh` prints byte-for-byte what it prints today. Do not touch any `report … "skipped: config is unusable"` line: `tests/readme.test.sh` (`doctor-skips`) reads them with a regex. `scripts/codeo-init.sh` is not edited.
- **Exit status** is `1` when any check failed and `0` otherwise, with or without the flag; a bad flag exits `2` and runs no check.
- **`meta.sh` keeps working with no repository, no `.codeo/` and `env -i`** (`works_in_an_empty_directory_with_no_repo`): the only thing it may source is `lib/mdcell.sh`, found through `BASH_SOURCE`, and that file sources nothing.
- **The three `No host record:` messages and the unreadable-record message are unchanged and print no table.**
- **Test style:** `tests/pipefail-safe.test.sh` fails a test statement that pipes into `grep -q`; read from a here-string (`<<<"$out"`) or a file.
- **Proofs.** The `shell` suite has no `filter`, so a task's proof is a `bash tests/run.sh <pattern>` run (the suite's own `test` command narrowed by `run.sh`'s pattern, which matches test file names) and the last task runs the whole suite. `build` is `true`.
- **Documentation:** no wiki module. The pages that move are in Tasks 4 and 5. No diagram: nothing here is a flow or a state.
- **Skill lease:** the footprint locks `skill:doctor` (Task 4) and `skill:meta` (Task 5, via `tests/meta-skill.test.sh`).
- **Footprint against other workflows:** `inflight.sh --except 243` reported none in flight.

## Review Focus

- A value containing `|` or `\`: one cell, `\|` and `\\` in the raw output (Tasks 1, 2, 3 each test it).
- A doctor detail that spans lines (`config_msg` is `2>&1` output): one row, newline turned into a space (Task 1 tests the helper; Task 3 tests a row).
- An empty value: `unknown: not recorded` in the row, never an empty cell (existing `missing_key_prints_not_recorded`, kept).
- A failing check in `--markdown`: the ❌ row prints, the table is complete, the exit is non-zero (Task 3).
- `doctor.sh` with an unknown argument: no check runs, nothing on stdout, exit 2 (Task 3).

---

### Task 1: `codeo_md_cell` in `lib/mdcell.sh`

**Files:**
- Create: `lib/mdcell.sh`, `tests/mdcell.test.sh`

**Interfaces:**
- Produces: `codeo_md_cell <text>` prints `<text>` on one line, with `\` → `\\`, `|` → `\|`, and each CR or LF → one space; prints nothing else. Sourcing the file defines the function and nothing more (no `set`, no output).

- [ ] **Step 1: Write the failing test.** `tests/mdcell.test.sh` follows the style of `tests/meta.test.sh` (`set -euo pipefail`, a `fail()` counting failures, a `cases=(…)` loop, `all cases passed` on success). It sources `lib/mdcell.sh` and asserts, by comparing `$(codeo_md_cell …)` to a literal: `plain text` unchanged; `a|b` → `a\|b`; `a\b` → `a\\b`; `a\|b` → `a\\\|b`; `$'a\nb'` → `a b`; `$'a\r\nb'` → `a  b`; the empty string → empty.
- [ ] **Step 2: Run it and see it fail.** Run `bash tests/run.sh mdcell`. Expected: FAIL naming `lib/mdcell.sh` as missing.
- [ ] **Step 3: Implement `codeo_md_cell` in `lib/mdcell.sh`** with parameter expansion (`${v//\\/\\\\}`, `${v//|/\\|}`, `${v//$'\r'/ }`, `${v//$'\n'/ }`), backslash first. Header comment names the two callers and says it escapes only what breaks a cell.
- [ ] **Step 4: Run it and see it pass.** `bash tests/run.sh mdcell` → `all cases passed` for `mdcell.test.sh` and exit 0.
- [ ] **Step 5: Commit** `lib/mdcell.sh tests/mdcell.test.sh` as `feat(lib): add codeo_md_cell for Markdown table cells (#243)`.

**Proof of done:** `bash tests/run.sh mdcell` exits 0.

### Task 2: `meta.sh` prints the table

**Files:**
- Modify: `scripts/meta.sh`, `tests/meta.test.sh`

**Interfaces:**
- Consumes: `codeo_md_cell` (Task 1).
- Produces: for a readable record, exactly this output, in this order — (1) the heading line (today's wording, unchanged); (2) for a late record only, the `Captured after creation: yes — …` line, today's wording; (3) a blank line; (4) `| Fact | Value | Likely stale |` and `|---|---|---|`; (5) thirteen rows `| <Fact> | <Value> | <mark> |` in today's order — `Captured`, `Created by` (`Recorded by` for a late record), `Container`, `Image`, `Host name`, `Host user`, `Host OS`, `Architecture`, `CPUs`, `Memory`, `Engine`, `LAN IP`, `Wi-Fi` — where `<Value>` is `codeo_md_cell` of the value (`unknown: not recorded` when empty) and `<mark>` is `⚠️` for `Host OS`, `Engine`, `LAN IP` and `Wi-Fi` and empty for the rest, written as `| <Fact> | <Value> | |` when empty; (6) a blank line; (7) one note: `This is a snapshot taken when the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.` — for a late record `This is a snapshot taken when the record was written, after the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.` (my call: the marker needs its key, and this keeps it to one line). Every `No host record:` path is untouched.

- [ ] **Step 1: Rewrite the tests first.** In `tests/meta.test.sh` add `row()`, which takes a fact, a value and a mark (`stale` or empty) and calls `has` on the exact line. Convert every `has 'Label: value'` to `row` (including the round-trip test); then change these cases and add the new ones:
  - `prints_every_fact_and_the_capture_time` → asserts the header, the separator and all thirteen rows, `Captured` first.
  - `stale_column_marks_exactly_four_rows` (replaces `snapshot_note_names_lan_ip_and_wifi_as_stale`): `grep -c '⚠️'` over the table rows is 4, on `Host OS`, `Engine`, `LAN IP`, `Wi-Fi`; the note line is the timely one above; no line contains `Most likely stale`.
  - `late_record_*` cases: heading, the warning line sits above the blank line and the table, `Recorded by` is a row, there is no `Created by` row, the last line is the late note.
  - `a_pipe_or_backslash_stays_in_one_cell`: `host_name=a|b\c` gives the line `| Host name | a\|b\\c | |`; every table line has the same number of unescaped `|` (header, separator and all thirteen rows) — count with `sed 's/\\.//g'` first.
  - `value_is_printed_verbatim_not_evaluated`: the expected row is `| Host name | $(touch …/pwned) \`id\` a=b=c \\n * | |` (the `\n` doubles its backslash).
  - `no_record_cases_print_no_table`: for the unreadable, container, sandbox and host cases `grep -c '^|'` is 0.
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh meta.test` → FAIL on the row checks.
- [ ] **Step 3: Implement in `scripts/meta.sh`:** source `lib/mdcell.sh` after the early-exit blocks (so the no-record paths load nothing); replace `show()` with `row <fact> <value> <stale?>`; print per the Interfaces block above; update the header comment (lines 4-17) to describe the table, the marker and the note.
- [ ] **Step 4: Run and see it pass.** `bash tests/run.sh meta` → exit 0 (this also runs `meta-skill.test.sh`, which still passes until Task 5 edits its pin).
- [ ] **Step 5: Commit** `scripts/meta.sh tests/meta.test.sh` as `feat(meta): show the host record as a Markdown table (#243)`.

**Proof of done:** `bash tests/run.sh meta` exits 0.

### Task 3: `doctor.sh --markdown`

**Files:**
- Modify: `scripts/doctor.sh`, `tests/doctor.test.sh`

**Interfaces:**
- Consumes: `codeo_md_cell` (Task 1).
- Produces: `doctor.sh [--markdown]`. With the flag, nothing is printed per check; after the last check it prints `| Check | Status | Detail |`, `|---|---|---|`, then one `| <check> | ✅ | <detail> |` or `| <check> | ❌ | <detail> |` per `report` call in call order, the check name unescaped and the detail through `codeo_md_cell`. Without it, `report()` prints `printf '%s %s: %s\n'` exactly as now. Any other argument: `usage: doctor.sh [--markdown]` on stderr, exit 2, before any check.

- [ ] **Step 1: Write the failing tests** in `tests/doctor.test.sh`, in its style (`run`, `fail`, the stub `gh`):
  - `doctor_markdown_prints_one_row_per_check`: the healthy project with `--markdown` (extend `run` to pass `"$@"`): rc 0; the first two lines are the header and separator; `grep -c '^| .* | ✅ |'` is 11 and `grep -c '^ok '` is 0; the rows come in today's order (`config`, `schema`, `codename`, …).
  - `doctor_markdown_marks_a_failing_check`: `GH_CHECKS=tests` with `--markdown` → a line `| ruleset | ❌ | main does not require: qc-verdict |`, every other row ✅, rc non-zero, and the plain run's exit code is the same.
  - `doctor_markdown_keeps_a_pipe_in_one_cell`: `codename` set to `a|b` → `| codename | ❌ | "a\|b" is not valid: …` and that row has the same unescaped-`|` count as the header.
  - `doctor_without_the_flag_is_unchanged`: the plain output of the healthy project has no line starting `|` and 11 `^ok ` lines (the existing case already counts these; this one adds the `|` check).
  - `doctor_rejects_an_unknown_argument`: `bash "$script" --markdwon` → rc 2, empty stdout, stderr starts `usage: doctor.sh`.
- [ ] **Step 2: Run and see them fail.** `bash tests/run.sh doctor.test` → the four `--markdown` cases FAIL; the existing ones pass.
- [ ] **Step 3: Implement in `scripts/doctor.sh`:** parse `$@` before the first `source` (only `--markdown` or none); `report()` appends `status<TAB>check<TAB>detail` to an array when markdown mode is on, else prints as now (and sets `failed=1` for non-`ok` either way); before `exit "$failed"` print the table when the mode is on. Source `lib/mdcell.sh` next to the other `lib/` sources. Update the header comment and the usage in it.
- [ ] **Step 4: Run and see them pass.** `bash tests/run.sh doctor` → exit 0 (covers `doctor.test.sh` and everything else whose name contains `doctor`).
- [ ] **Step 5: Commit** `scripts/doctor.sh tests/doctor.test.sh` as `feat(doctor): add --markdown to print the checks as a table (#243)`.

**Proof of done:** `bash tests/run.sh doctor` exits 0; `bash tests/run.sh containers` and `bash tests/run.sh init` still exit 0 (they read the plain lines).

### Task 4: `/codeo:doctor` passes the flag

**Files:**
- Modify: `skills/doctor/SKILL.md`, `tests/doctor.test.sh`

- [ ] **Step 1: Write the failing test.** `doctor_skill_runs_the_script_with_the_flag` in `tests/doctor.test.sh`: `grep -qF 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --markdown' "$plugin_root/skills/doctor/SKILL.md"`, and the file still says `Report its output verbatim`.
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh doctor.test` → FAIL on that case.
- [ ] **Step 3: Edit `skills/doctor/SKILL.md`:** the run line becomes `bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --markdown`, with a clause that the output is a table (✅ passes, ❌ fails). Nothing else changes; the closing-block and non-zero-exit sentences stay.
- [ ] **Step 4: Run and see it pass.** `bash tests/run.sh doctor` → exit 0; `bash tests/run.sh skills` → exit 0 (the skill linters).
- [ ] **Step 5: Commit** as `feat(doctor): the skill asks for the table (#243)`.

**Proof of done:** `bash tests/run.sh doctor` and `bash tests/run.sh skills` exit 0.

### Task 5: Documentation and changelog

**Files:**
- Modify: `docs/skills.md`, `README.md`, `.devcontainer/README.md`, `tests/meta-skill.test.sh`
- Create: `changelog.d/243.md`

What each page must say afterwards (the *why* stays in this plan):

- **`docs/skills.md` `## doctor`:** the sentence "It prints one `ok` or `fail` line per check" becomes: the script prints one `ok` or `fail` line per check, and with `--markdown`, which the skill passes, the same checks as a `Check | Status | Detail` table with ✅ and ❌; both forms exit non-zero when a check failed. Add `--markdown` to the stated run line.
- **`docs/skills.md` `## meta`:** the output is a `Fact | Value | Likely stale` table of thirteen rows under the heading, with `Created by` (`Recorded by` for a late record) as a row; `⚠️` marks Host OS, Engine, LAN IP and Wi-Fi; the late-record warning is a line above the table; the note says the record is a snapshot. Keep the `.codeo-sandbox` sentence (a test pins it).
- **`README.md` line 298:** `Recorded by:` / `Created by:` become "a `Recorded by` row instead of `Created by`"; keep the sentence that LAN IP, Wi-Fi and OS version are the facts most likely to have changed, and say the table marks them. **Line 570:** `/codeo:doctor` shows a table with one row per check (✅ or ❌); `doctor.sh` prints plain `ok`/`fail` lines without `--markdown`.
- **`.devcontainer/README.md` line 256:** same `Recorded by` wording.
- **`changelog.d/243.md`:** header lines `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, then two bullets ending `(#243).` — one for `/codeo:meta`'s table (marker, note, late warning above the table), one for `doctor.sh --markdown` and the skill (plain output unchanged, bad flag exits 2).

- [ ] **Step 1: Write the failing checks** in `tests/meta-skill.test.sh`: the `Recorded by:` pin on `.devcontainer/README.md` becomes a pin on the text `a \`Recorded by\` row`; add `grep -qF 'Fact | Value | Likely stale'` on the `## meta` section of `docs/skills.md`, `grep -qF 'Check | Status | Detail'` and `--markdown` on its `## doctor` section, and `--markdown` on the changelog text (`$cl`, which already reads fragments).
- [ ] **Step 2: Run and see it fail.** `bash tests/run.sh meta-skill` → FAIL on the new pins.
- [ ] **Step 3: Make the five documentation edits above.** Then `grep -rn 'Created by:\|Recorded by:' README.md docs .devcontainer .sbx` (excluding `docs/plans`) must list no sentence that still describes a `Label:` line.
- [ ] **Step 4: Run and see it pass.** `bash tests/run.sh meta-skill` → exit 0; `bash tests/run.sh readme` → exit 0; `bash tests/run.sh changelog` → exit 0; `bash tests/run.sh skills-doc` → exit 0.
- [ ] **Step 5: Commit** the five files and the fragment as `docs: describe the meta and doctor tables (#243)`.

**Proof of done:** the four `bash tests/run.sh <pattern>` runs in Step 4 exit 0.

### Task 6: Whole-suite check

- [ ] **Step 1:** `bash tests/run.sh`. Expected: exit 0 and no `FAIL` line.
- [ ] **Step 2:** a run in this checkout, by eye: `bash scripts/meta.sh` prints the table with `⚠️` on four rows (or the container's `No host record:` line, which is the correct answer when this container has no record), and `bash scripts/doctor.sh --markdown` prints a table whose rows match `bash scripts/doctor.sh` line for line.

**Proof of done:** `bash tests/run.sh` exits 0.

## Self-review

- **Coverage:** criterion 1-2 Task 2; 3 Task 2 (note, no stale paragraph); 4 Task 2 (late cases); 5 Task 2 (`no_record_cases_print_no_table`); 6 Task 3; 7 Task 3 (`…is_unchanged`; `codeo-init.sh` is untouched and its tests run in Task 3's proof); 8 Task 3; 9 Tasks 1-3; 10 Tasks 2, 3 and 5.
- **Types:** `codeo_md_cell` is the one name, defined in Task 1 and used in Tasks 2 and 3.
- **Calls made in drafting, approved at the gate:** the note keeps a short key for the marker (`⚠️ marks the facts most likely to have changed since`); an unknown `doctor.sh` argument exits 2 with a usage line.
