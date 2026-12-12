# Fix the leftovers from the clock time-buckets work (#351) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The clock's network bucket counts chained, piped, MCP and WebFetch calls; `compare` says why it cannot read an issue; the clock docs and the five `SKILL.md` table steps agree with the code and with each other.

**Architecture:** Three code edits and a set of doc edits. `lib/clock.jq` `network($c)` splits a Bash command into segments and is true when any segment is a network command. The tool-call bucket choice also sends `mcp__*` and `WebFetch` calls to network. `scripts/clock.sh compare` stops hiding `github.sh` failures. No change to the Log line format.

**Tech Stack:** bash, `jq`; tests are `tests/*.test.sh` run by `bash tests/run.sh`.

**Spec:** none; the issue (`.codeo/351/init.md`, Outcome) and `.codeo/done/244/qc.md` round 5 (K1-K4, K6) are the design.

## Global Constraints

- **Chained commands (decided).** A Bash call is `network` when any `&&`/`||`/`;`/`|`/`&`/newline/`$( )`/backtick segment (quotes stripped first, as now) is `gh`, `github.sh`, `curl`, `wget` or `git [-C p] push|fetch|pull|clone|ls-remote`. The whole call's time is network: segments cannot be timed apart, so a slow non-network step in a chain over-counts. It is written down as a limit.
- **MCP and WebFetch (decided).** Tool names starting `mcp__` and `WebFetch` are `network`. The engineer-prompt rule still comes first.
- **Same-tag hosts (decided).** Written down as a limit, not fixed: the Log line carries only `<os>-<arch>`, and changing it is out of scope. Hostless runs (`unrecorded`) share one column.
- **Out of scope.** Pricing, money cost, any new bucket, and how the Log line is written.
- **Invariants:** none configured, so no invariant check applies.
- **Environment:** none configured; no task carries `Needs lease:` or `Runs on:`.
- **Documentation:** the change is mostly documentation: `docs/clock.md`, `docs/benchmark-issue.md`, the five `skills/*/SKILL.md`, and a `changelog.d/351.md` fragment. No wiki module, so no wiki page moves.
- **Proof form.** Suite `shell`: `bash tests/run.sh <pattern>` runs the matching test files and must print `all cases passed` and exit 0; the last task runs the whole suite.

### Footprint

- files: `lib/clock.jq`, `scripts/clock.sh`, `docs/clock.md`, `docs/benchmark-issue.md`, `skills/init/SKILL.md`, `skills/plan/SKILL.md`, `skills/implement/SKILL.md`, `skills/qc/SKILL.md`, `skills/close/SKILL.md`, `tests/clock.test.sh`, `tests/clock-skills.test.sh`, `tests/fixtures/clock/expected.tsv`, `tests/fixtures/clock/`, `changelog.d/351.md`, `docs/plans/2026-12-11-clock-leftovers-351.md`
- wiki: none
- exclusive: `skill:init`, `skill:plan`, `skill:implement`, `skill:qc`, `skill:close`
- sequenced: none

## Task 1: Network classifier (K1-K2)

**Files:** modify `lib/clock.jq` (the `network` def, the `b:` choice near the tool segments, the header comment); create fixtures under `tests/fixtures/clock/`; modify `tests/fixtures/clock/expected.tsv`.

- [ ] **Step 1: Failing fixtures.** Add transcripts: `git fetch && make test`; `gh issue list | jq .`; `echo "a; b" && ls` (quoted `;`, no network segment, stays tools); an `mcp__` call; a `WebFetch` call; `ls && pwd` (stays tools). Add each row to `expected.tsv`.
- [ ] **Step 2: Watch it fail.** Run `bash tests/run.sh clock.test`; the chained, MCP and WebFetch rows fail on `network`.
- [ ] **Step 3: Implement.** Split the quote-stripped command on the separators and test each segment with the existing two patterns. Map `.name | startswith("mcp__") or . == "WebFetch"` to `"network"`. Update the header comment.
- [ ] **Step 4: Proof.** `bash tests/run.sh clock.test` prints `all cases passed`.

## Task 2: `compare` says why it cannot read the issue (K4)

**Files:** modify `scripts/clock.sh` (the two `github.sh` calls in `compare`); modify `tests/clock.test.sh`.

- [ ] **Step 1: Failing test.** In an empty scratch directory with no `.codeo/config.json`, run `clock.sh compare` with no `--file`; assert stderr names the missing config and suggests `--file`.
- [ ] **Step 2: Watch it fail.** `bash tests/run.sh clock.test` shows the case failing (today stderr is `/dev/null`).
- [ ] **Step 3: Implement.** Let `github.sh`'s stderr through, or capture it, and `die` with a line naming `.codeo/config.json` and `--file`.
- [ ] **Step 4: Proof.** `bash tests/run.sh clock.test` prints `all cases passed`.

## Task 3: One snapshot rule in the five skills and the clock doc (K3)

**Files:** modify the table step of `skills/{init,plan,implement,qc,close}/SKILL.md`; modify `docs/clock.md` ("Exits without a clock"); modify `tests/clock-skills.test.sh`.

- [ ] **Step 1: Failing test.** In `tests/clock-skills.test.sh`, assert that no `SKILL.md` contains `an exit that wrote no Log line takes a snapshot`, and that `docs/clock.md` lists the same no-clock exits as each `SKILL.md`.
- [ ] **Step 2: Watch it fail.** `bash tests/run.sh clock-skills` fails on all five skills.
- [ ] **Step 3: Edit.** One rule everywhere: a stop that writes no Log line takes no snapshot and prints no tables; every exit that writes a Log line snapshots right before it. Replace "Only the stops that do no work…" in `docs/clock.md` with that rule.
- [ ] **Step 4: Proof.** `bash tests/run.sh clock-skills` and `bash tests/run.sh closing-exits` both print `all cases passed`.

## Task 4: Documentation of behaviour and limits (K6, same-tag)

**Files:** modify `docs/clock.md` (Network rows at lines 33 and 39, the benchmark paragraph, Limits); modify `docs/benchmark-issue.md`.

- [ ] **Step 1: Edit.** Remove "from anywhere" from both docs: `compare` without `--file` needs a configured project, or `--file`. Describe the new Network rule and MCP/WebFetch. In Limits, replace the "chains … counts as tools" bullet with the over-count limit, and add: hosts sharing an `<os>-<arch>` tag are not told apart, and hostless runs fall into one `unrecorded` column.
- [ ] **Step 2: Proof.** `grep -c 'from anywhere' docs/clock.md docs/benchmark-issue.md` prints `0` for both, and `bash tests/run.sh docs` prints `all cases passed`.

## Task 5: Changelog fragment

**Files:** create `changelog.d/351.md` (format of `changelog.d/244.md`: a `Safe to bump mid-workflow: yes` line, a blank line, bullets ending `(#351)`).

- [ ] **Step 1: Proof.** `bash tests/run.sh changelog` prints `all cases passed`.

## Task 6: Whole suite

- [ ] **Step 1: Proof.** `bash tests/run.sh` exits 0.
