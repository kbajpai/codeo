# Close the Documentation Leftovers from the v1.4.0 Work — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make nine pages and comments say what the code does: `docs/release-checklist.md` step 5 (the ruleset check under `gate.mode: local`), `CONTRIBUTING.md` (what fails `doctor`'s `gate` row), `docs/gate.md` "First run", two `install.sh` messages, the overlay home-sync pointer, the `usage.sh` agy-runs line, and the accepted ISO-8601 offset forms.

**Architecture:** One pull request on this branch, one commit per task. Every edit is text: Markdown pages, and comment lines in `scripts/clock.sh`, `scripts/usage.sh`, `lib/epoch.jq` and `lib/clock.jq`. No executable line changes, so no new test is written; each task is proved by a `grep` that fails before the edit and passes after it, plus the page guards. The code is the authority: each task names the lines to re-read before writing.

**Tech Stack:** Markdown, bash comments, jq comments, `bash tests/links.test.sh`, `bash tests/readme.test.sh`, `bash tests/env-docs.test.sh`, `bash tests/changelog.test.sh`, `bash tests/run.sh` (suite `shell`).

**Spec:** issue #487 (acceptance criteria in `.codeo/487/init.md` → Outcome); `.codeo/done/483/qc.md` round 2, F7 and F8; `.codeo/done/483/implement.md` Notes ("Promises for `/codeo:triage`"); the proof comment on #483 of 2026-12-18T20:53Z, point 8, for what ran on real hardware.

```mermaid
flowchart LR
  T1[1 release-checklist step 5] --> T2[2 CONTRIBUTING gate row]
  T2 --> T3[3 gate.md First run]
  T3 --> T4[4 installing.md two messages]
  T4 --> T5[5 home-sync pointer]
  T5 --> T6[6 usage line and offset forms]
  T6 --> T7[7 changelog fragment]
  T7 --> T8[8 whole suite]
  T8 --> Q[/codeo:qc/]
```

Tasks 1-6 are independent of each other; the order is only the order of the issue.

## Global Constraints

- **No behaviour changes.** In `scripts/clock.sh`, `scripts/usage.sh`, `lib/epoch.jq` and `lib/clock.jq` only comment lines (starting `#`) change. `install.sh`, `scripts/doctor.sh`, `scripts/gate.sh` and `tools/rulesets.sh` are read, never edited (`install.sh` is in `SHA256SUMS`).
- **Each sentence comes from the code, not from this plan.** Re-read the cited lines before writing; line numbers drift. When the code does not bear out a clause given here, leave the clause out and say so in the task's report.
- **Page style.** Present tense; no issue numbers, no "now", and no host name of the engineer's (`studio.lan` appears in no page). Match the sentence style of the paragraph being edited.
- **The offset wording, used everywhere in Task 6:** the zone is `Z`, `±HH:MM` or `±HHMM` (in comments that already write `+HH:MM / -HH:MM`, add `+HHMM / -HHMM` in the same style).
- **Page guards.** `bash tests/links.test.sh` and `bash tests/readme.test.sh` keep ending `all cases passed` after every page edit: every backticked path, link and anchor resolves, and each contents table matches its headings. No heading is added, renamed or removed.
- **The changelog is edited only through a fragment** (`changelog.d/487.md`, Task 7), never `CHANGELOG.md`.
- **Documentation moved, by page:** `docs/release-checklist.md` (Task 1), `CONTRIBUTING.md` (Task 2), `docs/gate.md` (Task 3), `docs/installing.md` (Task 4), `docs/setting-up.md` and `.devcontainer/README.md` (Task 5), `docs/clock.md` and `docs/handoff.md` (Task 6). No wiki module. No flow changes, so no Mermaid block in a page changes.
- **Exclusive resources:** none (no file under `skills/**` or `tests/*-skill.test.sh`). No shared environment (no `Needs lease:` task), no invariants document, no other workflow in flight. Every task is proved in this checkout; no task runs on the engineer's host.
- **Known sandbox failure**, unchanged: `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want 15, got 127). It is the only failure allowed in Task 8.
- **Out of scope:** #476, #482, #461, #407 and #397 (which also names `docs/release-checklist.md`, other sentences) stay as they are.

---

### Task 1: `docs/release-checklist.md` step 5 says what checks the rulesets under `gate.mode: local`

**Files:**
- Modify: `docs/release-checklist.md` (step 5: the paragraph starting "`doctor` includes the ruleset checks" and the paragraph starting "The list must show all four rulesets").

**Read first:** `scripts/doctor.sh` (the `ruleset_rows=( … )` line and the `elif [[ $gate_mode == local ]]` branch, about `:633` and `:662-664`; the `gate` row, about `:892-935`); `tools/rulesets.sh` (`check`); `.codeo/config.json` (`gate.mode`).

**Text afterwards.** The command block keeps its three commands. Then:
- The existing sentences about what `doctor`'s ruleset rows want are kept, opened with the condition that makes them true: with `gate.mode` `"github"` (the default).
- New: with `gate.mode` `"local"`, which this repository sets, `doctor` reads no ruleset. Its `ruleset` row and the six `ruleset-*` rows (seven rows) print `ok` with `not checked, gate.mode is local`, so `doctor`'s exit 0 proves nothing about the rulesets. `bash tools/rulesets.sh check` is then the only ruleset check; it compares the live rulesets with `.github/rulesets/` and does not do `doctor`'s `ruleset-claims` check, which nothing runs under `local`.
- `doctor` is still run in step 5 for its other rows (`board`, `gh-scopes`, `gate`). Run it on the Linux gatekeeper or in a dev container: on a macOS host checkout of this repository its `gate` row fails (stock macOS has neither `flock` nor `setsid`) and `doctor` exits 1 whatever the rulesets are.
- "…`bash tools/rulesets.sh check` and `bash scripts/doctor.sh` must both exit 0 before the next step" is kept, with "on that machine" (or the equivalent) so it agrees with the sentence above.

- [ ] **Step 1: Failing check.** Run: `grep -c 'not checked, gate.mode is local' docs/release-checklist.md; grep -c 'only ruleset check' docs/release-checklist.md; grep -c 'setsid' docs/release-checklist.md`. Expected: `0`, `0`, `0`.
- [ ] **Step 2: Make the edits.**
- [ ] **Step 3: Proof.** The same three commands each print `1` or more; `grep -c 'ruleset-claims' docs/release-checklist.md` prints at least `2`; `bash tests/links.test.sh` and `bash tests/readme.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit** `docs/release-checklist.md`.

### Task 2: `CONTRIBUTING.md` names everything that fails `doctor`'s `gate` row

**Files:**
- Modify: `CONTRIBUTING.md` (section "The local merge queue here", the sentence starting "Because the config is shared").

**Read first:** `scripts/doctor.sh`, the `gate` row (about `:892-935`): the `for r in flock setsid git gh jq shellcheck` loop, the `tar` test under `macMode != off`, the `setsid --wait` probe, the shellcheck pin, and the `ssh` probe, which is reached only when `macMode` is not `off`.

**Text afterwards.** The one sentence becomes these statements, in this order:
- Because the config is shared, `/codeo:doctor` prints its `gate` row in every checkout.
- The row fails when any of `flock`, `setsid`, `git`, `gh`, `jq` or `shellcheck` is not on `PATH`, or `tar` when `macMode` is not `off`; when `setsid` has no `--wait`; or when `shellcheck` is not the pinned version.
- Stock macOS has neither `flock` nor `setsid`, so every macOS host checkout of this repository gets `fail gate` and `doctor` exits 1 there; run `doctor` on the Linux gatekeeper or in a dev container.
- Only when `macMode` is not `off` does it look at `ssh`. A missing `ssh` command and a host that does not answer are alike: they fail the row under `required` and are `unverified` (printed as `ok`, noted) under `advisory`. Missing `ssh` is not in the list of commands that always fail the row, and the page says so; check this against the `elif ! command -v ssh` branch and the `gate_mac_state` lines of `scripts/doctor.sh` before writing.
- The closing clause about `bash tools/rulesets.sh check` and `ruleset-claims` is kept as it is.

- [ ] **Step 1: Failing check.** Run: `grep -c 'fails on a machine without `flock` or `setsid`' CONTRIBUTING.md; grep -c 'Stock macOS' CONTRIBUTING.md`. Expected: `1`, `0`.
- [ ] **Step 2: Make the edits.**
- [ ] **Step 3: Proof.** The same commands print `0`, `1`. `sed -n '/^## The local merge queue here/,$p' CONTRIBUTING.md | grep -c '`tar`'` prints at least `1`, and the same with `'is not `off`'` prints at least `1`. `bash tests/links.test.sh` and `bash tests/readme.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit** `CONTRIBUTING.md`.

### Task 3: `docs/gate.md` "First run" lists only what has not run

**Files:**
- Modify: `docs/gate.md` (section "First run", its first two sentences).

**What ran** (the proof comment on #483, point 8; nothing else is claimed): on a Linux gatekeeper and a real Mac, with the Mac host read from `gate.macHost` in `.codeo/config.json`, `codeo gate run <PR#> --dry-run` exited 0 and wrote nothing, and `codeo gate run <PR#> --no-merge` exited 0 and wrote one proof comment ("validated, not merged") with the Mac's suites passing. The pull request was closed unmerged. Earlier, a dry-run with the host set in `CODEO_GATE_MAC_HOST` exited 0.

**Text afterwards.** The first sentence says what has run on real hardware: the dry-run, and `--no-merge` with its proof comment, on a Linux gatekeeper and a real Mac, with the Mac host set in `CODEO_GATE_MAC_HOST` and with it read from `gate.macHost` in `.codeo/config.json`; each exited 0. The second: two things have not been run, a pull request that merges through the gate and `codeo gate watch`. The rest of the paragraph (start with `--dry-run`, then `--no-merge`, before letting `watch` merge; `TZ` unset; the shellcheck pin) is unchanged. No pull request number and no host name.

- [ ] **Step 1: Failing check.** Run: `grep -c 'Four things have not been run' docs/gate.md; grep -c 'Two things have not been run' docs/gate.md`. Expected: `1`, `0`.
- [ ] **Step 2: Make the edit.**
- [ ] **Step 3: Proof.** The same commands print `0`, `1`. `sed -n '/^## First run/,$p' docs/gate.md | grep -c 'codeo gate watch'` prints at least `1`, and the same with `'gate.macHost'` prints at least `1`. `bash tests/links.test.sh`, `bash tests/readme.test.sh` and `bash tests/gate.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit** `docs/gate.md`.

### Task 4: `docs/installing.md` documents the replaced-command line and the part-way failure line

**Files:**
- Modify: `docs/installing.md` (the sentence starting "`--replace-command` replaces the command at that path"; the paragraph starting "Every file is downloaded into a temporary directory").

**Read first:** `install.sh`, the move pass and the report loop (about `:737-790`): the undo of already-moved files, `die "could not write $dest; nothing changed"`, `die "install failed part-way: …"`, and `say "$dest was not codeo's own command; replaced by codeo's own"`; and `tests/install.test.sh` near the strings `install failed part-way` and `was not codeo's own command; replaced`, which show the full printed lines with the `install: ` prefix.

**Text afterwards:**
- After the `--replace-command` sentence: when it does replace a command that was not codeo's own, the installer prints `install: <path> was not codeo's own command; replaced by codeo's own`, then `install: wrote <path>`.
- In the "Every file is downloaded" paragraph, after the sentences on refusals: the files are written by moving them into place, the helper files first and `codeo` last. When a move fails, the files already moved are put back and the installer stops with `could not write <path>; nothing changed`. When a file cannot be put back either, it stops with `install: install failed part-way: <files> are new, <files> still old; run install.sh again to finish` and exit 1. State the stream and exit status only as the code and the test show them.

- [ ] **Step 1: Failing check.** Run: `grep -c 'install failed part-way' docs/installing.md; grep -c "replaced by codeo's own" docs/installing.md`. Expected: `0`, `0`.
- [ ] **Step 2: Make the edits.**
- [ ] **Step 3: Proof.** The same commands print `1`, `1`. `grep -c 'run install.sh again to finish' docs/installing.md` prints `1`. `bash tests/links.test.sh` and `bash tests/readme.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit** `docs/installing.md`.

### Task 5: `docs/setting-up.md` and `.devcontainer/README.md` point at the home-sync sentence

**Files:**
- Modify: `docs/setting-up.md` (the numbered step starting "In a project that already has `.codeo/overlays/init.md`", step 5 of its list).
- Modify: `.devcontainer/README.md` (the numbered step with the same opening, step 8 of its list).

**Read first:** `docs/home-checkout.md`, the paragraph starting "Each home skill's overlay" (the authority, not edited); `templates/containers/.codeo/overlays/init.md`, `triage.md`, `cleanup.md` and `issue.md`, the sentence starting "Then, when the check exited 0, run `bash .devcontainer/scripts/home-sync.sh`".

**Text afterwards.** Each step gains, at its end: the `init`, `triage`, `cleanup` and `issue` overlays are seeds too, so a project that already has them adds the home-sync sentence to each by hand, copying it from `templates/containers/.codeo/overlays/<skill>.md` (written with the `<plugin>/` prefix where the step already writes that path so); until it does, entering the home with `codeo` still syncs and only the skills do not. Then a link to the "Keeping the home checkout current" section of `docs/home-checkout.md` (`home-checkout.md#keeping-the-home-checkout-current` from `docs/setting-up.md`, `../docs/home-checkout.md#keeping-the-home-checkout-current` from `.devcontainer/README.md`).

- [ ] **Step 1: Failing check.** Run: `grep -c 'home-sync sentence' docs/setting-up.md .devcontainer/README.md`. Expected: `0` for both files.
- [ ] **Step 2: Make the edits.**
- [ ] **Step 3: Proof.** The same command prints `1` for both files. `bash tests/links.test.sh`, `bash tests/readme.test.sh` and `bash tests/devcontainer.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit** the two files.

### Task 6: The `usage.sh` agy-runs line is documented, and every statement of the accepted offsets agrees with `lib/epoch.jq`

**Files:**
- Modify: `docs/handoff.md` (the paragraph "The log carries the cost", the sentence "zone `Z` or `±HH:MM`", about `:544-545`): it becomes "zone `Z`, `±HH:MM` or `±HHMM`".
- Modify: `docs/clock.md` (section "The Log time part", the paragraph starting "When agy ran inside the invocation"; section "Unmeasured buckets", the bullet "A resumed session with no invocation marker"; section "Environment variables", the `CODEO_CLOCK_NOW` row).
- Modify: `scripts/clock.sh` (header comment only: the `snap <skill> [--since <ISO-8601 UTC>]` line and the `CODEO_CLOCK_NOW (ISO-8601 UTC)` line).
- Modify: `scripts/usage.sh` (header comment only: the line starting "--since must be ISO-8601").
- Modify: `lib/epoch.jq` (comment line 2), `lib/clock.jq` (the comment starting "Time arithmetic is jq's fromdateiso8601").

**Read first:** `lib/epoch.jq`, the `test("^…(Z|[+-][0-9]{2}:?[0-9]{2})$")` line: the authority for the zone forms. `scripts/clock.sh`: `--since` and `CODEO_CLOCK_NOW` both reach `epoch` (`--since` at the `include "epoch"; $s | epoch` check; the end through `lib/clock.jq`'s `$end | epoch`), so both accept an offset. `scripts/usage.sh`, the `agy_rows=$(codeo_agy_rows …) || { … }` block: the line goes to stderr, `agy_rows` becomes `[]`, and the run goes on. `tests/agy-usage.test.sh` near `the agy runs could not be read` pins the exact line.

**Text afterwards:**
- `docs/clock.md`, after "A line without an agy run is exactly the line without this group.": when the agy records cannot be read, `usage.sh` prints `usage.sh: the agy runs could not be read; the agy rows are left out` on stderr and prints the line without the agy groups; it does not stop.
- `docs/clock.md`, the resumed-session bullet: "(a time with `Z` or a `±HH:MM` offset)" becomes "(a time with `Z`, or a `±HH:MM` or `±HHMM` offset)".
- `docs/handoff.md`: "zone `Z` or `±HH:MM`" becomes "zone `Z`, `±HH:MM` or `±HHMM`".
- `docs/clock.md`, the `CODEO_CLOCK_NOW` row: "this ISO-8601 UTC time" becomes "this ISO-8601 time (`Z` or an offset, as for `--since`)".
- `scripts/clock.sh`: `[--since <ISO-8601 UTC>]` becomes `[--since <ISO-8601>]`, as the script's own usage message already writes it, and `CODEO_CLOCK_NOW (ISO-8601 UTC)` becomes `CODEO_CLOCK_NOW (ISO-8601, zone Z, ±HH:MM or ±HHMM, as --since)`; the `--since` sentence of the same comment names the three zone forms once.
- `scripts/usage.sh:11`, `lib/epoch.jq:2`: "zone Z or +HH:MM / -HH:MM" gains the unseparated form: `Z`, `+HH:MM / -HH:MM` or `+HHMM / -HHMM`.
- `lib/clock.jq`: "(Z or a +HH:MM offset)" becomes "(Z, or a ±HH:MM or ±HHMM offset)".

- [ ] **Step 1: Failing check.** Run: `grep -c 'ISO-8601 UTC' scripts/clock.sh docs/clock.md; grep -c 'HHMM' scripts/clock.sh scripts/usage.sh lib/epoch.jq lib/clock.jq docs/clock.md docs/handoff.md; grep -c 'the agy runs could not be read' docs/clock.md`. Expected: `2` and `1`; `0` for all six files; `0`.
- [ ] **Step 2: Confirm the behaviour the text will state.** Run: `jq -n -L lib 'include "epoch"; ["2026-12-18T10:00:00Z", "2026-12-18T15:30:00+05:30", "2026-12-18T15:30:00+0530"] | map(epoch) | unique | length'`. Expected: `1`.
- [ ] **Step 3: Make the edits.** Comment lines only in the four code files: `git diff -U0 scripts/clock.sh scripts/usage.sh lib/epoch.jq lib/clock.jq | grep '^[+-][^+-]' | grep -vc '^[+-]#'` must print `0`.
- [ ] **Step 4: Proof.** Step 1's commands print `0` and `0`; at least `1` for all six files; `1`. `bash tests/clock.test.sh`, `bash tests/usage.test.sh`, `bash tests/agy-usage.test.sh`, `bash tests/env-docs.test.sh`, `bash tests/links.test.sh` and `bash tests/readme.test.sh` each end `all cases passed`; `bash tools/shellcheck.sh` exits 0. `grep -c 'HHMM' docs/handoff.md` prints `1` (it printed `0` before).
- [ ] **Step 5: Commit** the six files.

### Task 7: The changelog fragment

**Files:**
- Create: `changelog.d/487.md`.

**Content.** Three header lines, then a blank line, then the bullets:

```
Config schema: 1 (unchanged)
Shared state: none
Safe to bump mid-workflow: yes
```

One bullet per group of pages, each ending `(#487)`, in the past-release style of `CHANGELOG.md` (what the page says, present tense): the release checklist and the contributing page on the ruleset check and the `gate` row under `gate.mode: local`; the gate page's "First run"; the installing page's two installer lines; the setting-up page and the container README on the home-sync sentence; the clock page on the `usage.sh` agy-runs line and the `±HHMM` offset.

- [ ] **Step 1: Failing check.** Run: `bash tools/changelog.sh cat | grep -c '#487'`. Expected: `0`.
- [ ] **Step 2: Write the fragment.**
- [ ] **Step 3: Proof.** The same command prints the number of bullets written (at least `4`). `d=$(mktemp -d) && cp -r CHANGELOG.md changelog.d tools "$d" && (cd "$d" && bash tools/changelog.sh assemble v9.9.9 2027-01-01 >/dev/null && sed -n 5p CHANGELOG.md)` prints `Config schema: 1 (unchanged)`. `bash tests/changelog.test.sh` ends `all cases passed`.
- [ ] **Step 4: Commit** `changelog.d/487.md`.

### Task 8: The whole suite

**Interfaces:** Consumes Tasks 1-7. Produces: the evidence for `/codeo:qc` and for the last acceptance criterion.

- [ ] **Step 1: Run the suite.** Run: `bash tests/run.sh | tail -3`. Expected: the known sandbox failure only (Global Constraints): `failed: review.test.sh` and no other file.
- [ ] **Step 2: Record** in `.codeo/487/implement.md`, per task, which code lines each added sentence was checked against, and any clause left out because the code did not bear it out. Commit nothing else.

`/codeo:qc` follows.

---

**Criteria map:** criterion 1 — Task 1 · criterion 2 — Task 2 · criterion 3 — Task 3 · criterion 4 — Tasks 4, 5, 6 · criterion 5 — Task 6 · criterion 6 — every task's "Read first", Task 8.
