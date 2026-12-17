# usage.sh and clock.sh `--since` / offset-`ts` fix, and the #359 leftovers — Implementation Plan (#451)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `usage.sh` and `clock.sh snap` never end in a bare `jq` error on a `--since` that is not an ISO-8601 time or on an agy record whose `ts` has a `+HH:MM` offset; and the five leftovers of #359 (fixture content, handoff doc, the `agy-runs.sh` comment, Copilot's `cache.sh` thread) are closed.

**Architecture:** Both scripts already have, or can include, one ISO-8601 reader: `lib/epoch.jq` (`epoch`: fractions stripped, zone `Z` or `±HH:MM`, anything else stops with `not an ISO-8601 time: …`). `usage.sh` keeps a second, narrower `epoch` of its own (`scripts/usage.sh:59`), applied to the agy rows' `first` field (`:64`), which is what kills it on an offset `ts`. The plan deletes that copy, includes `lib/epoch.jq`, compares the transcript's timestamps by epoch seconds like `lib/clock.jq` does, and checks a given `--since` once, up front, in both scripts.

```mermaid
flowchart TD
    A["usage.sh / clock.sh snap --since V"] --> B{"V is ISO-8601?<br/>jq include epoch"}
    B -- no --> X["exit 1, one line:<br/>&lt;script&gt;.sh: --since is not an ISO-8601 time: V"]
    B -- yes --> C["agy rows: lib/agy-rows.jq (already epoch-based)"]
    B -- yes --> D["Claude rows: transcript ts compared as epoch seconds"]
    C --> E["usage.sh: first → lib/epoch.jq (offset ts now fine)"]
    C -. "unreadable record" .-> W["usage.sh: one warning, agy rows left out"]
```

**Tech Stack:** Bash, jq (1.6+), the repository's `shell` suite (`bash tests/run.sh`), `tools/shellcheck.sh`.

**Spec:** none — issue #451 is the specification; the reasoning is in this header and `.codeo/451/plan.md`.

**Decisions.**

| Choice | Decision | Rejected, and why |
|---|---|---|
| Q1 — non-ISO `--since` in `usage.sh` | Refuse, always, with `usage.sh: --since is not an ISO-8601 time: <value>`, exit 1; accept offsets; compare epoch seconds | A `codeo:` prefix: every other `usage.sh` failure says `usage.sh:`. Accepting it: `--since yesterday` would go on printing a wrong line with exit 0 |
| Q2 — `clock.sh snap` | The same check, `clock.sh: --since is not an ISO-8601 time: <value>` | `usage.sh` only: leaves the two scripts disagreeing about one flag |
| Q3 — `cache.sh` verdict | No `yes` verdict. `no` only when `cache_read_tokens > 0` on the second run **and** (`cache_read_tokens > input_tokens` or `total_tokens == input + cached + output`); everything else `unverified` | A comment that `yes` is conditional: a rerun could still record a wrong `yes` into `cache_in_input` |
| Offset or odd record `ts` in `usage.sh` | Read through `lib/epoch.jq`, never a second copy | Widening the local `epoch`: two readers drift again |
| Record file unreadable | `codeo_agy_rows … \|\| agy_rows='[]'` plus one `usage.sh:` warning on stderr; the Claude part of the line is kept | Dying: a cost line is advisory and must not stop a skill |
| Fixture content (F2) | `cached-sample.json` keeps `usage`, `duration_seconds`, `num_turns` only; `cache.sh` writes it that way | Hand-editing once: a rerun would put the path and the conversation id back |
| `agy-runs.sh` comment (F4) | One `printf` in append mode is best effort for a short line, not a strict POSIX or NFS atomicity guarantee; no mention of pipe-buffer size | Citing `PIPE_BUF`: it is a pipe/FIFO limit, not a regular-file one |

## Global Constraints

- **Invariants:** none configured (`.invariants` is absent), so there is no document to check against.
- **Out of scope** (the issue's): what is recorded for agy runs, how `usage.sh` prices tokens, other agy work.
- **Behaviour that changes on purpose:** `usage.sh qc --since <non-ISO>` with no record file exits 1 (it exited 0 and printed `nothing recorded since <value>`); and a transcript entry in the same second as `--since` but with a fraction (`…:20.500Z` against `…:20Z`) is now counted, as `clock.sh` already counts it (`tests/clock.test.sh`, `clock_snap_since_compares_epoch_seconds_not_strings`). Output with a valid `--since` and no agy record is otherwise byte-for-byte today's.
- **Existing tests keep passing:** `tests/clock.test.sh`'s `clock_snap_since_that_is_not_a_time_names_it` only needs the message to contain `not an ISO-8601 time: yesterday`; Task 2 tightens it.
- **Proofs.** The `shell` suite has no single-test `filter`, so a task's proof is the suite's runner on the one test file the task touches (`bash tests/run.sh <substring of the file name>`), and Task 6 runs the whole suite and `tools/shellcheck.sh`. Each code task is written test first: the failing test, its expected failure, then the code.
- **Documentation:** Task 5 moves `docs/handoff.md` (agy rows in the cost line; the `--since` rule), `docs/clock.md` (the `--since` rule) and adds `changelog.d/451.md` (`CHANGELOG.md` is only assembled at release). Task 4 updates `tests/fixtures/agy/README.md`. No wiki module is configured, so no wiki page.
- **No shared environment and no exclusive resource:** nothing here touches `skills/**` or `tests/*-skill.test.sh`, so no lease is named and every task is proved in this checkout.

## File Structure

| File | Change |
|---|---|
| `scripts/usage.sh` | include `lib/epoch.jq`, drop the local `epoch`, validate `--since`, compare epoch seconds, guard `codeo_agy_rows`, header comment |
| `scripts/clock.sh` | validate `--since` in `snap` |
| `tests/agy-usage.test.sh`, `tests/clock.test.sh` | new and tightened cases |
| `tests/fixtures/agy/cache.sh`, `tests/agy-cache-verdict.test.sh` (new) | verdict rule and its test |
| `tests/fixtures/agy/cached-sample.json`, `tests/fixtures/agy/README.md`, `tests/agy-fixtures.test.sh` | F2 and the dropped `yes` |
| `lib/agy-runs.sh` | F4 comment |
| `docs/handoff.md`, `docs/clock.md`, `changelog.d/451.md` | documentation |

---

### Task 1: `usage.sh` — offset `ts`, non-ISO `--since`, unreadable record

**Files:** Modify `scripts/usage.sh`, `tests/agy-usage.test.sh` (append to its `usage.sh` section, which has `run_repo`, `record`, `run_usage`, `nomin`, `transcript`, `base`, `usid`, `stamp`, `agy_ok`).

- [ ] **Step 1: failing tests.** Append these cases after `usage_two_runs_two_labels`:
  - `usage_offset_ts_reads_like_z`: two repos, one record at `2026-01-01T03:30:00+01:00`, one at `2026-01-01T02:30:00Z` (same `ok_usage`, duration 11.817843635). `usage.sh qc` exits 0 on both and `nomin` of the two lines is equal; `usage.sh qc --agy-only` on the offset repo exits 0 and prints `${stamp}$agy_ok`; the line still holds `$claude_ok`.
  - `usage_since_not_iso_is_refused`: for each of `yesterday`, `2026-01-01`, `2026-01-01 01:00:00`, in a repo with a record and in one without: exit 1, stdout empty, stderr exactly `usage.sh: --since is not an ISO-8601 time: <value>`.
  - `usage_since_offset_means_the_instant`: `qc --since 2026-01-01T03:00:00+01:00` and `qc --since 2026-01-01T02:00:00Z` (the transcript's sonnet turn is at 02:00Z) give the same `nomin` line, and it holds `$claude_ok`.
  - `usage_unreadable_record_keeps_the_claude_part`: a record file with `chmod 000`; skipped (print `skip`, assert nothing) when `[[ -r <file> ]]` still holds, as it does for root. Otherwise exit 0, the line equals `$base` by `nomin`, stderr is `usage.sh: the agy runs could not be read; the agy rows are left out`.
- [ ] **Step 2: see them fail.** Run `bash tests/run.sh agy-usage`. Expected: FAIL on the first, second, third and fourth case, e.g. exit 5 with `jq: error … does not match format "%Y-%m-%dT%H:%M:%SZ"`, and `stderr … want [usage.sh: --since is not …] got [jq: error …]`.
- [ ] **Step 3: implement** in `scripts/usage.sh`.
  - After the argument loop, when `$since` is non-empty: `jq -n -L "$lib" --arg s "$since" 'include "epoch"; $s | epoch' >/dev/null 2>&1 || die "--since is not an ISO-8601 time: $since"`, with `lib=$(cd "$(dirname "${BASH_SOURCE[0]}")/../lib" && pwd)` set once beside the existing `source` lines. (`die` already prefixes `usage.sh: ` and exits 1.)
  - `agy_rows=$(codeo_agy_rows "$sid" "$since") || { echo "usage.sh: the agy runs could not be read; the agy rows are left out" >&2; agy_rows='[]'; }`.
  - In the main `jq` call: add `-L "$lib"`; begin the program with `include "epoch";` and delete its own `def epoch`; compute `($since | epoch) as $lo`; replace the string test `.timestamp >= $since` with `. + {t: (try (.timestamp | epoch) catch null)} | select(.t != null and .t >= $lo)` inside the first `select`, keep `unique_by(.message.id)`, and take `$cstart` as `(map(.t) | min)` (it is already epoch seconds). The `$agystart` line stays and now reads an offset `first` through the shared `epoch`.
  - Header comment: one sentence, `--since` must be ISO-8601 (zone `Z` or `±HH:MM`); anything else stops with one `usage.sh:` line.
- [ ] **Step 4: proof of done.** `bash tests/run.sh agy-usage` exits 0 and prints `all cases passed`; and `bash tests/run.sh usage` (every file with `usage` in its name) exits 0.
- [ ] **Step 5: commit** `scripts/usage.sh tests/agy-usage.test.sh`.

### Task 2: `clock.sh snap` — the same `--since` check

**Files:** Modify `scripts/clock.sh`, `tests/clock.test.sh`.

- [ ] **Step 1: failing test.** Tighten `clock_snap_since_that_is_not_a_time_names_it` (`tests/clock.test.sh`): run `snap qc --since yesterday` with and without an agy record (`codeo_agy_runs_file` in a scratch repository, as `tests/agy-usage.test.sh` does; or without when the test has no repository — one case suffices if it has none, and the plan's implementer notes it); assert exit exactly 1, stdout empty, stderr exactly `clock.sh: --since is not an ISO-8601 time: yesterday`. Add `2026-01-01` as a second bad value.
- [ ] **Step 2: see it fail.** `bash tests/run.sh clock.test` — expected FAIL on `exit` (got 5) and on the exact message (got `jq: error (at <unknown>): not an ISO-8601 time: yesterday`).
- [ ] **Step 3: implement.** In `scripts/clock.sh`, right after `since=${4:?--since needs a timestamp}` (inside the `if -n ${3:-}` block): `jq -n -L "$plugin_lib" --arg s "$since" 'include "epoch"; $s | epoch' >/dev/null 2>&1 || die "--since is not an ISO-8601 time: $since"`. `plugin_lib` is set at line 86, before the use.
- [ ] **Step 4: proof of done.** `bash tests/run.sh clock` exits 0 and each file prints `all cases passed`.
- [ ] **Step 5: commit** `scripts/clock.sh tests/clock.test.sh`.

### Task 3: `cache.sh` — no `yes`, and `no` only on cached tokens

**Files:** Create `tests/agy-cache-verdict.test.sh`; modify `tests/fixtures/agy/cache.sh`.

- [ ] **Step 1: failing test.** `tests/agy-cache-verdict.test.sh` in the house style (`assert_eq`, scratch `mktemp -d`, `all cases passed`). It exits 0 printing `skip: timeout is not installed` when `timeout` is missing (`cache.sh` needs it). For each case it copies `tests/fixtures/agy/cache.sh` to `$scratch/fx/cache.sh` (the script writes beside itself), puts a stub `agy` first on `PATH` (`agy usage` exits 0; any other call prints `$STUB_DIR/run-<n>.json`, `n` counting calls from a file), sets `HOME` to a scratch directory, runs it, and reads `input-includes-cache:` from `$scratch/fx/cache-result.txt`. Each run file is `{"status":"SUCCESS","usage":{…}}`. Cases (input / cached / output / total, first run then second):
  - `copilot`: 1000/400/50/1050 both runs → `unverified` (the thread's own numbers).
  - `cached_first_zero_second`: first 1000/400/50/1050, second 1000/0/50/1050 → `unverified`.
  - `cache_above_input`: 14842/18253/4902/19744 both → `no`.
  - `total_sums_cache`: 1000/400/50/1450 both → `no`.
  - `both_zero`: 1000/0/50/1050 both → `unverified`.
- [ ] **Step 2: see it fail.** `bash tests/run.sh agy-cache-verdict` — expected FAIL on `copilot` (got `yes`) and on `cached_first_zero_second` (got `no`).
- [ ] **Step 3: implement.** In `tests/fixtures/agy/cache.sh` replace the `cr`/`cr1` if-chain with: `if [ "$cr" -gt 0 ] && { [ "$cr" -gt "$in" ] || [ "$total" -eq $((in + cr + outtok)) ]; }; then verdict=no; else verdict=unverified; fi`, delete the now unused `cr1`, and reword its header comment to say `yes` is never written because `total == input + output` holds whether or not `input_tokens` holds the cache reads (agy 1.5.31 leaves them out of `total_tokens` either way) — the thread's reasoning, in one line.
- [ ] **Step 4: proof of done.** `bash tests/run.sh agy-cache-verdict` exits 0 printing `all cases passed`; `bash -n tests/fixtures/agy/cache.sh` exits 0.
- [ ] **Step 5: commit** `tests/fixtures/agy/cache.sh tests/agy-cache-verdict.test.sh`.

### Task 4: the fixture — no path, no conversation id, no `yes`

**Files:** Modify `tests/fixtures/agy/cached-sample.json`, `tests/fixtures/agy/cache.sh`, `tests/fixtures/agy/README.md`, `tests/agy-fixtures.test.sh`.

- [ ] **Step 1: failing tests** in `tests/agy-fixtures.test.sh`: change the `input-includes-cache:` check to `(no|unverified)`; add `check`s that `cached-sample.json` holds no `/home/` (`bash -c '! grep -q "/home/" "$1"' _ "$fx/cached-sample.json"`), has no `conversation_id` key, and that its keys are exactly `duration_seconds num_turns usage` (`jq -e 'keys == ["duration_seconds","num_turns","usage"]'`); and that `cache.sh` writes it through that filter (`grep -q "{usage, duration_seconds, num_turns}" "$fx/cache.sh"`).
- [ ] **Step 2: see them fail.** `bash tests/run.sh agy-fixtures` — expected FAIL on the three new `cached-sample.json` checks and on the `cache.sh` check.
- [ ] **Step 3: implement.** Replace `cp "$work/second.json" "$dir/cached-sample.json"` in `cache.sh` with `jq -c '{usage, duration_seconds, num_turns}' "$work/second.json" >"$dir/cached-sample.json"`; rewrite the committed sample from itself, `jq -c '{usage, duration_seconds, num_turns}' tests/fixtures/agy/cached-sample.json`, to a temp file and move it over (do not rerun agy). README: the `cached-sample.json` row says the second run reduced to `usage`, `duration_seconds` and `num_turns` (no conversation id, no local path) and still ends `real`; the `cache-result.txt` row says `input-includes-cache: no\|unverified`.
- [ ] **Step 4: proof of done.** `bash tests/run.sh agy-fixtures agy-usage` exits 0 (the tests that read the fixture still pass); `grep -c "/home/\|conversation_id" tests/fixtures/agy/cached-sample.json` prints `0`.
- [ ] **Step 5: commit** the four files by name.

### Task 5: the comment, the pages and the changelog fragment

**Files:** Modify `lib/agy-runs.sh`, `docs/handoff.md`, `docs/clock.md`; create `changelog.d/451.md`.

- [ ] **Step 1: the F4 comment.** In `lib/agy-runs.sh`'s `codeo_agy_record` header, replace `One printf, so concurrent appends do not interleave.` with: one `printf` in append mode, which is best effort for a short line and not a strict POSIX or NFS atomicity guarantee (`codeo_agy_rows` skips a line that does not parse). No mention of pipe-buffer size.
- [ ] **Step 2: `docs/handoff.md`, "The log carries the cost".** After "tokens per model, subagents included" add that one `agy <model>` group per agy model that ran in the invocation follows the Claude groups (the headless runs `review.sh run` recorded), and that `--since` must be an ISO-8601 time, zone `Z` or `±HH:MM`, or the script stops with one line naming the value.
- [ ] **Step 3: `docs/clock.md`, the "resumed session" bullet (line 265).** Add that a `--since` that is not ISO-8601 stops `clock.sh snap` with `clock.sh: --since is not an ISO-8601 time: <value>` (exit 1), and that an offset is read as the instant it names.
- [ ] **Step 4: `changelog.d/451.md`** in the shape of `changelog.d/457.md` (headers `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, a blank line, then bullets): `usage.sh` and `clock.sh snap` stop with one `<script>.sh: --since is not an ISO-8601 time: <value>` line instead of a bare `jq` error, and `usage.sh` reads an agy record whose `ts` has a `+HH:MM` offset (#451); `cache.sh` never records `input-includes-cache: yes` and `cached-sample.json` holds no local path or conversation id (#451); the cost-line documentation names the agy rows (#451).
- [ ] **Step 5: proof of done.** `! grep -n "do not interleave" lib/agy-runs.sh` exits 0; `grep -n "agy" docs/handoff.md` shows the new sentence in "The log carries the cost"; `bash tests/run.sh links changelog agy-usage` exits 0 (links resolve, the fragment parses, the reader still works).
- [ ] **Step 6: commit** the four files.

### Task 6: the whole suite

- [ ] **Step 1:** `bash tests/run.sh` exits 0 with no failing file; `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 2:** the reproduction, one last time, from a scratch repository with one transcript and one record line at `2026-01-01T03:30:00+01:00`: `usage.sh qc` and `clock.sh snap qc` exit 0 and still print the non-agy usage; `usage.sh qc --since yesterday` and `clock.sh snap qc --since yesterday` exit 1 with one line each. (Done by the tests of Tasks 1-2; this run is the end-to-end look.)
- [ ] **Step 3:** no commit; `/codeo:implement` hands the branch to `/codeo:qc`.

## Review Focus

1. `--since` with an offset, or a transcript entry in the same second with a fraction, must land on the same side of the line in `usage.sh` as in `clock.sh` — Task 1.
2. A bad `--since` must stop before any transcript or record is read, with or without an agy record file — Tasks 1 and 2.
3. `cache.sh` must never say `yes`, and must say `no` only on a second run with cached tokens — Task 3.
