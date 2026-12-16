# Record agy tokens and duration in usage.sh and clock.sh — Implementation Plan (#359)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every successful headless `agy` run (`review.sh run`, any review point) leaves its model label, duration, turn count and tokens in a per-repository record outside git, `.codeo/` and the working tree, and `usage.sh`, `clock.sh snap/table/run` and the docs read it and report it, without double-counting `thinking_tokens` and without changing what `review.sh run` prints or exits with.

**Architecture:** `review.sh run` appends one JSON line per success to `<git common dir>/codeo/agy-runs.jsonl` (shared by every linked worktree, so init's scratch-worktree map run is visible from the main checkout). One jq filter, `lib/agy-rows.jq`, turns that file into token rows for a session and a time window, applying the one token formula; `usage.sh` prints those rows after the Claude groups, `lib/clock.jq` adds them to the snapshot's `tokens`, and `clock.sh run` reads them back from Log lines. Time is untouched: agy's seconds stay in the `tools` bucket.

```mermaid
flowchart LR
    R["review.sh run (success)"] -->|"codeo_agy_record: one line"| F[("&lt;git-common-dir&gt;/codeo/agy-runs.jsonl")]
    F -->|"codeo_agy_rows sid since end<br/>lib/agy-rows.jq"| U["usage.sh &lt;skill&gt; [--agy-only]<br/>cost part of a Log line"]
    F -->|"--argjson agy"| C["clock.sh snap → lib/clock.jq<br/>tokens: scope agy"]
    C --> T["clock.sh table<br/>Tokens table agy row"]
    U -->|"Log line: … · agy &lt;model&gt; N in + N cached / N out (…)"| L["dossier ## Log"]
    L --> RUN["clock.sh run / compare<br/>agy tokens in the totals"]
```

**Tech Stack:** Bash, jq (1.8 here; the suites run under 1.6+), the repository's `shell` suite (`tests/run.sh`, `tests/fixtures/agy/stub-agy.sh`), `shellcheck`, and one real signed-in `agy` for Task 1 only.

**Spec:** none — issue #359 is the specification; the reasoning is in this header and in `.codeo/359/plan.md`. The standing references, `docs/clock.md` and `docs/review-engine.md`, are updated by Task 8.

**Decisions.**

| Choice | Decision | Rejected, and why |
|---|---|---|
| Where a run is kept | `<git common dir>/codeo/agy-runs.jsonl`, one line per success | Under `.codeo/`: `wiki.sh fingerprint-check` hashes it, and init's scratch worktree is deleted before `usage.sh` runs. Per-worktree `.git/`: the scratch worktree's record would die with it |
| What a line stores | agy's own figures, raw (`usage` as printed) plus `ts`, `point`, `session`, `model`, `duration_seconds`, `num_turns` | Storing computed `input`/`cached`: a later correction of the formula (Task 1) would need a migration |
| Which runs a line counts | Same repository (the file), same `CLAUDE_CODE_SESSION_ID`, `ts` in the skill's window | Mapping review point to skill: `map` runs under init, `tests` under implement, `wiki` under close or wiki, so point ≠ skill |
| Token formula | Applied when read, by one jq def: `cached = cache_read_tokens`; `input = input_tokens − cache_read_tokens` when Task 1 finds cached tokens inside `input_tokens`, else `input_tokens`; `output = output_tokens`; `thinking_tokens` shown, never added | Adding `thinking_tokens` (already inside `output_tokens`: 9928 + 982 = 10910 in `ok-sample.json`) |
| Time | agy seconds stay in `tools`; the duration is shown beside the tokens only (Q1 of the issue's own dossier) | Moving agy time to `model`: changes the clock's contract and `compare` |
| Q1 (map line) | **A**: `usage.sh <skill> --agy-only` prints agy rows only; init's map line uses it; `clock.sh run` adds the tokens of an unclocked line only when every group on it is an agy row | **B** a rule naming step `init`: wrong for any later cost-only agy line. **C** leave them out: the map's tokens are in no total |
| Q2 (cache) | **A**: two short live prompts in Task 1, no repository content; falls back to "cached tokens are inside `input_tokens`", marked unverified, when `cache_read_tokens` stays 0 | **B** assume without a run. **C** engineer runs it |
| Q3 (table) | **A**: agy row label carries `(<n> run(s), <duration>)`; the five columns stay | **B/C** a sixth `Time` column: changes every step's table |
| Cost-line row | `agy <model> <in> in + <cached> cached / <out> out (<t> thinking, <dur>, <n> run(s))`: the parenthesis has no ` · `, so `clock.sh run`'s `re_tok` reads the row unchanged | A separate ` · agy: …` clause: `run` would not parse it |
| Window comparison | `ts` against `since`/`end` by epoch seconds, through one shared `lib/epoch.jq` also used by `lib/clock.jq` | A string compare, or a second copy of `epoch` |

## Global Constraints

- **Invariants:** none configured (`.invariants` is absent), so there is no document to check against.
- **`review.sh run` keeps its contract:** stdout is only `.structured_output`, the same exit codes (10–15, 2, 1, 130, 143), the same manifest. Recording happens only on the success path and its failure is a one-line `codeo: agy run not recorded: <why>` on stderr, never a changed exit code.
- **Nothing is written under `.codeo/` or the working tree** by recording; `wiki.sh fingerprint-check` is unaffected.
- **No new dependency.** Bash and jq only; portable to the GNU-free and macOS suites (`date -u +%Y-%m-%dT%H:%M:%SZ`, no `date -d`, no `readlink -f`, no `git rev-parse --path-format`).
- **Output without agy is byte-for-byte today's:** `usage.sh`'s line, the snapshot JSON, `clock.sh table`, and `clock.sh run`'s JSON and footnote.
- **Money, re-attributed time, failed and timed-out runs are out of scope** and the docs say so.
- **Proofs.** The `shell` suite has no single-test `filter`, so a task's proof is the suite's own runner on the one test file the task touches (`bash tests/run.sh <pattern>`, a substring of the file name), and Task 8 runs the whole suite (`bash tests/run.sh`) and `bash tools/shellcheck.sh`. There are no environment tasks and no `Needs lease:` or `Runs on:` markers: every command runs in this checkout's shell, including Task 1's live `agy` (signed in in this container).
- **Documentation:** Task 8 moves `docs/clock.md`, `docs/review-engine.md` and `docs/dossier.md`; no wiki module is configured, so no wiki page.
- **Skill resource:** the plan edits `skills/init/SKILL.md` and `tests/init-skill.test.sh`, both under the exclusive `skill:init` (footprint below).

## Review Focus

Failure modes the issue implies but no criterion tests; each has its test in the owning task.

1. A hostile or odd `.model` (a pipe, ` · `, a newline, 500 characters) must not break a Log line or a Markdown cell — Task 2 (label sanitising).
2. Many short runs: `0.4 s` ×3 is `1 s` after summing the floats, not `0 s` after rounding each — Task 2.
3. A record that cannot be written (read-only `.git/codeo`, not a git repository) must leave the review's stdout and exit code alone — Task 3.
4. A run at exactly `since` or exactly `CODEO_CLOCK_NOW`, with `+HH:MM`-offset bounds, is inside the window; a run one second outside is not — Task 2 and 5.
5. A `usage` object missing a field, or no `usage` at all, records zeros and still counts the run and its duration — Task 3.

---

## File Structure

| File | Responsibility |
|---|---|
| `lib/epoch.jq` (new) | `def epoch`: ISO-8601 → epoch seconds; moved out of `lib/clock.jq`, included by it and by `lib/agy-rows.jq` |
| `lib/agy-rows.jq` (new) | the one filter and the one token formula: runs → rows for a session and window |
| `lib/agy-runs.sh` (new) | `codeo_agy_runs_file`, `codeo_agy_record`, `codeo_agy_rows`: path, writer, reader wrapper |
| `scripts/review.sh` | calls `codeo_agy_record` on the success path |
| `scripts/usage.sh` | agy rows in the cost line; `--agy-only` |
| `lib/clock.jq`, `scripts/clock.sh` | snapshot rows, table row, `run` totals and footnote |
| `skills/init/SKILL.md` | the map's Log line uses `--agy-only` |
| `tests/agy-usage.test.sh` (new) | reader, writer, `usage.sh`, `--agy-only` |
| `tests/clock.test.sh`, `tests/init-skill.test.sh`, `tests/agy-fixtures.test.sh`, `tests/wiki-fingerprint.test.sh` | extended |
| `tests/fixtures/agy/` | `cache.sh`, `cached-sample.json`, `cache-result.txt`, README rows |
| `docs/clock.md`, `docs/review-engine.md`, `docs/dossier.md`, `changelog.d/359.md` | what is recorded, where, and what is not |

---

### Task 1: Verify on a live cached run whether `input_tokens` includes `cache_read_tokens`

**Files:**
- Create: `tests/fixtures/agy/cache.sh`, `tests/fixtures/agy/cached-sample.json`, `tests/fixtures/agy/cache-result.txt`
- Modify: `tests/fixtures/agy/README.md`, `tests/agy-fixtures.test.sh`

**Interfaces:**
- Produces: `cache-result.txt` with the lines `agy-version: <x>`, `cache-read-tokens: <n>`, `input-tokens: <n>`, `total-tokens: <n>`, `output-tokens: <n>` and `input-includes-cache: yes|no|unverified` — Task 2 sets `cache_in_input` from the last line (`no` → false, `yes` and `unverified` → true).

- [ ] **Step 1: Failing test.** In `tests/agy-fixtures.test.sh` add `check`s: `cache.sh`, `cached-sample.json` and `cache-result.txt` exist and are not empty; `cache-result.txt` has an `input-includes-cache:` line whose value is `yes`, `no` or `unverified`; `cached-sample.json` has `usage.cache_read_tokens` as a number; `README.md` has rows for the three files ending `real` (`cache.sh` ends `synthetic`).
- [ ] **Step 2: Run it.** `bash tests/run.sh agy-fixtures` — FAIL on the missing files.
- [ ] **Step 3: Write `cache.sh`**, in the style of `capture.sh`: refuse unless `agy usage` exits 0; send the same short fixed prompt (no repository content, nothing but that prompt goes to Google) with the same `--json-schema` twice, in `--output-format json` and `--mode plan`, each from a `mktemp -d`; save the second run's stdout as `cached-sample.json`; write `cache-result.txt`. `input-includes-cache` is `yes` when `total_tokens == input_tokens + output_tokens` and `cache_read_tokens > 0` and `input_tokens >= cache_read_tokens`; `no` when `total_tokens == input_tokens + cache_read_tokens + output_tokens`; `unverified` when `cache_read_tokens` is 0 on both runs. Tell the engineer, before running it, that two short prompts with no repository content go to Google. Then run `bash tests/fixtures/agy/cache.sh`.
- [ ] **Step 4: README rows and test pass.** Add the three rows to the README table (and the formula finding as one sentence under "Other behaviour recorded here"); `bash tests/run.sh agy-fixtures` — PASS.
- [ ] **Step 5: Commit** `tests/fixtures/agy/cache.sh tests/fixtures/agy/cached-sample.json tests/fixtures/agy/cache-result.txt tests/fixtures/agy/README.md tests/agy-fixtures.test.sh`.

**Proof of done:** `bash tests/run.sh agy-fixtures` exits 0 and prints no `FAIL`.

---

### Task 2: The reader — `lib/epoch.jq`, `lib/agy-rows.jq`, `codeo_agy_runs_file`, `codeo_agy_rows`

**Files:**
- Create: `lib/epoch.jq`, `lib/agy-rows.jq`, `lib/agy-runs.sh`, `tests/agy-usage.test.sh`
- Modify: `lib/clock.jq` (replace its `def epoch` with `include "epoch";`), `scripts/clock.sh` (its `jq -s -f lib/clock.jq` call gains `-L "<plugin>/lib"`)

**Interfaces:**
- Produces `lib/agy-runs.sh` (sourced, no top-level effects):
  - `codeo_agy_runs_file [dir]` — prints the absolute path `<common dir>/codeo/agy-runs.jsonl` of the repository containing `dir` (default `.`); exit 1, no output, outside a repository. The common dir is resolved with `(cd "$top" && cd "$(git rev-parse --git-common-dir)" && pwd -P)`.
  - `codeo_agy_rows <session> <since> [<end>]` — prints one JSON array (`[]` when there is no file, no session, or no run in the window) of rows `{model, scope: "agy", input, cached, output, thinking, total, duration, runs}`, one per label, sorted by `model`; `duration` is whole seconds, the sum of the runs' `duration_seconds` rounded once; `<end>` empty means no upper bound.
- Produces `lib/epoch.jq`: `def epoch:` exactly as `lib/clock.jq` has it today (fractions stripped, `Z` or `±HH:MM`, a non-ISO time stops with `not an ISO-8601 time: …`).
- Row rules (`lib/agy-rows.jq`, run as `jq -nR -L lib -f lib/agy-rows.jq --arg sid … --arg since … --arg end … < file`): a line that is not a JSON object is skipped; a run counts when `.session == $sid` (and `$sid != ""`) and `since <= epoch(.ts) <= end`; label `"agy"` plus `" <model>"` when `.model` is non-empty after sanitising (each character outside `[A-Za-z0-9._:/-]` becomes `_`, cut to 64 characters); missing `usage` fields are 0; `def cache_in_input: <bool>;` is the one place Task 1's finding lands.

- [ ] **Step 1: Failing tests** in `tests/agy-usage.test.sh` (scratch repo via `git init`, `HOME` and `CLAUDE_CONFIG_DIR` in a `mktemp -d`, as `tests/usage.test.sh` does; records written by hand with `printf`). Cases, each with its exact assertion: `rows_empty_without_file` → `[]`; `thinking_not_added` — one run with `usage` of `ok-sample.json` and `cache_in_input` as Task 1 found → `output` 982, `thinking` 965, `total` equals the run's `total_tokens` when cached is 0; `cached_split` — `input_tokens` 1000, `cache_read_tokens` 400: with `cache_in_input` true → `input` 600, `cached` 400, `total` 1000 + `output`; `rows_by_label` — a run with `.model` and one without give rows `agy` and `agy gemini-4-neon-high`, sorted; `label_sanitised` — model `a | b · c` + 500 `x` → no `|`, no space, ≤ 64 chars after `agy `; `durations_summed_before_rounding` — three runs of 0.4 s → `duration` 1, `runs` 3; `window_bounds` — runs at `since`, at `end`, one second before `since`, one second after `end` → the first two only, also with `since` written `2026-01-01T01:00:00+01:00`; `other_session_and_other_repo_not_counted` — a run with another `session`, and the same record in a second repository, are absent; `bad_line_skipped` — a non-JSON line between two good ones → both good ones read; `runs_file_in_worktree` — `codeo_agy_runs_file` from a `git worktree add` directory prints the main checkout's `.git/codeo/agy-runs.jsonl`; `runs_file_outside_repo` → exit 1.
- [ ] **Step 2: Run** `bash tests/run.sh agy-usage` — FAIL (`lib/agy-runs.sh` missing).
- [ ] **Step 3: Implement** the three library files as specified above; set `cache_in_input` from `tests/fixtures/agy/cache-result.txt`; move `epoch` to `lib/epoch.jq` and make `lib/clock.jq` and its one caller use it.
- [ ] **Step 4: Run** `bash tests/run.sh agy-usage clock` — PASS (the existing `clock.test.sh` proves the `epoch` move changed nothing).
- [ ] **Step 5: Commit** the five library and test files plus `lib/clock.jq` and `scripts/clock.sh`.

**Proof of done:** `bash tests/run.sh agy-usage clock` exits 0.

---

### Task 3: The writer — `codeo_agy_record`, called by `review.sh run`

**Files:**
- Modify: `lib/agy-runs.sh`, `scripts/review.sh`, `tests/agy-usage.test.sh`, `tests/wiki-fingerprint.test.sh`

**Interfaces:**
- Consumes: Task 2's `codeo_agy_runs_file`.
- Produces: `codeo_agy_record <point> <agy-output-file> <configured-model>` — appends one line `{"ts","point","session","model","duration_seconds","num_turns","usage"}` (`ts` from `date -u +%Y-%m-%dT%H:%M:%SZ`, `session` from `CLAUDE_CODE_SESSION_ID` or `""`, `model` from the output's `.model`, else the configured model, else `""`, `usage` as agy printed it, `{}` when absent); one `printf` so concurrent appends do not interleave; creates `<common dir>/codeo/` when missing; exit 0 on success, else exit 1 with `codeo: agy run not recorded: <why>` on stderr (not a repository, not writable). In `review.sh run`'s success branch it is called just before `jq '.structured_output'`, as `codeo_agy_record "$point" "$out_file" "$model" || true`, with `CLAUDE_CODE_SESSION_ID` read from `review.sh`'s own environment (the strip applies only to agy's child).

- [ ] **Step 1: Failing tests.** In `tests/agy-usage.test.sh`, with `review.sh` driven through `stub-agy.sh` (`review.agy.command` set as `tests/review.test.sh` does; `AGY_STUB_MODE=reply` and `AGY_STUB_REPLY` to a file made from `ok-sample.json` plus, per case, a `model` field and a `usage` object): `success_records_one_line` — one line, `point` `qc`, `session` as exported, `duration_seconds` 11.817843635, `num_turns` 1, usage intact; `stdout_unchanged` — stdout is exactly `jq .structured_output` of the reply and the exit is 0; `model_precedence` — `.model` wins over `review.agy.model`, which wins over empty (labels via `codeo_agy_rows`: `agy m1`, `agy m2`, `agy`); `failure_records_nothing` — modes `error`, `timeout`, `garbage`, `wrong-shape` exit 13, 12, 14, 14 as before and leave no new line; `usage_missing_fields_are_zero` — `usage` absent and `usage` with only `input_tokens` → run counted, zeros elsewhere; `unwritable_record_warns` — `chmod a-w` on `.git/codeo` → stdout and exit 0 unchanged, one stderr line starting `codeo: agy run not recorded:`; `outside_repo_warns` — run from a non-repository directory → same; `worktree_run_visible_in_main` — `review.sh run map …` from a linked worktree, then `codeo_agy_rows` from the main checkout shows it; `no_writes_in_tree` — `git status --porcelain` and a hash of `.codeo/` identical before and after a run. In `tests/wiki-fingerprint.test.sh` add `fingerprint_survives_agy_run`: after the existing case's `review.sh run wiki` stub run, `wiki.sh fingerprint-check` still passes.
- [ ] **Step 2: Run** `bash tests/run.sh agy-usage wiki-fingerprint` — FAIL on the new cases.
- [ ] **Step 3: Implement** `codeo_agy_record` and the one call in `review.sh` (source `lib/agy-runs.sh` beside its other `source` line).
- [ ] **Step 4: Run** `bash tests/run.sh agy-usage wiki-fingerprint review` — PASS (`review.test.sh` proves the exit codes and stdout of every existing path).
- [ ] **Step 5: Commit** `lib/agy-runs.sh scripts/review.sh tests/agy-usage.test.sh tests/wiki-fingerprint.test.sh`.

**Proof of done:** `bash tests/run.sh agy-usage wiki-fingerprint review` exits 0.

---

### Task 4: `usage.sh` prints agy rows, and `--agy-only`

**Files:**
- Modify: `scripts/usage.sh`, `tests/agy-usage.test.sh`, `tests/usage.test.sh`

**Interfaces:**
- Consumes: `codeo_agy_rows` (Task 2), with `since` from the same value `usage.sh` uses today.
- Produces: `usage.sh <skill> [--since <ISO>] [--agy-only]`. Each agy row is one group after the Claude groups: `agy[ <model>] <in> in + <cached> cached / <out> out (<t> thinking, <dur>, <n> run|runs)` — figures rounded with the script's existing `n`, `<dur>` compact (`1m04s`, `0m12s`), `1 run` / `2 runs`. Elapsed minutes start at the earliest of the first Claude entry and the first agy run. `--agy-only` prints `codeo <ver> · ` plus the agy groups joined by ` · `, no minutes, no Claude groups, and `nothing recorded since <since>` when there is none. With no agy run in the window every output is byte-for-byte today's.

- [ ] **Step 1: Failing tests.** `tests/usage.test.sh` unchanged cases keep passing (they are the "same line as before" proof). In `tests/agy-usage.test.sh`: `usage_adds_agy_row` — a transcript as `usage.test.sh` builds it plus one recorded run inside the window → the line ends `… · agy 9.9k in + 0 cached / 982 out (965 thinking, 0m12s, 1 run)` (figures from `ok-sample.json`); `usage_no_agy_run_identical` — same transcript, no record → output equal to the pre-change output; `usage_ignores_run_before_since_other_session_other_repo`; `usage_two_runs_two_labels`; `agy_only_prints_only_agy` and `agy_only_none` (`nothing recorded since <since>`); `--agy-only` accepted before or after `--since`.
- [ ] **Step 2: Run** `bash tests/run.sh agy-usage usage` — FAIL.
- [ ] **Step 3: Implement** in `scripts/usage.sh`: parse `--agy-only` and `--since` in any order; call `codeo_agy_rows "$sid" "$since"`; pass the rows to the existing jq program as `--argjson agy`; format as above.
- [ ] **Step 4: Run** `bash tests/run.sh agy-usage usage` — PASS.
- [ ] **Step 5: Commit** `scripts/usage.sh tests/agy-usage.test.sh tests/usage.test.sh`.

**Proof of done:** `bash tests/run.sh agy-usage usage` exits 0.

---

### Task 5: Snapshot and table — `clock.jq` rows, `clock.sh table` agy row

**Files:**
- Modify: `lib/clock.jq`, `scripts/clock.sh`, `tests/clock.test.sh`

**Interfaces:**
- Consumes: `codeo_agy_rows "$sid" "$since" "$end"` (end is `CODEO_CLOCK_NOW` or now).
- Produces: `clock.jq` takes `--argjson agy <rows>`; the snapshot's `tokens` gains the rows (`scope: "agy"`, fields as Task 2 plus `duration`, `runs`, `thinking`), after the `subagents` rows and before the `all` row, which also sums them. `clock.sh table` prints each agy row between the subagent rows and `All models`, its Model cell `<model> (<n> run|runs, <m>m <ss>s)` (`dur(true)` form, e.g. `agy gemini-4-neon-high (2 runs, 1m 04s)`). Buckets, `unmeasured`, `log` and every snapshot field without agy are unchanged.

- [ ] **Step 1: Failing tests** in `tests/clock.test.sh` (using `snap_fixture` and a hand-written record in the scratch repo): `snap_agy_row` — one fixture snapshot with a run inside the window → `tokens` has the agy row with the expected five figures and `duration`; the `all` row equals the Claude `all` plus the agy row; `snap_buckets_still_sum_to_wall` — the five buckets sum to `wall` and equal the no-agy snapshot's buckets; `snap_no_agy_identical` — `jq -S` of the snapshot equals the one with an empty record; `snap_window_excludes_run_after_end_and_other_session`; `table_agy_row` — the table has `| agy … (1 run, 0m 12s) | 9.9k | 0 | 982 | 10.9k |`, a singular and a plural case, and `All models` with the sum; `log_unchanged` — `clock.sh log` of the snapshot has no agy text and the same ` · time:` line.
- [ ] **Step 2: Run** `bash tests/run.sh clock` — FAIL.
- [ ] **Step 3: Implement** the `--argjson agy` input and the extended `token_rows` in `lib/clock.jq`; the `snap` call in `scripts/clock.sh`; the agy branch of the `table` token loop.
- [ ] **Step 4: Run** `bash tests/run.sh clock` — PASS.
- [ ] **Step 5: Commit** `lib/clock.jq scripts/clock.sh tests/clock.test.sh`.

**Proof of done:** `bash tests/run.sh clock` exits 0.

---

### Task 6: `clock.sh run` reads agy rows and cost-only agy lines

**Files:**
- Modify: `scripts/clock.sh`, `tests/clock.test.sh`

**Interfaces:**
- Produces, inside `clock.sh run`: `entry()` splits the cost part on ` · `; for each segment matching `re_tok` the label is the text before the figures, and a group is an agy group when the label is `agy` or starts `agy `. The token total of an entry is unchanged (every group, parsed as today, so a clocked line's agy rows are in its step). New: an entry **without** a time part whose groups are all agy groups (at least one) adds its tokens to its step and to the total, is still counted `unclocked`, and adds one to a count `agyLines`. An unclocked entry with any Claude group (`implement`'s `spec tests by agy`) adds nothing, as today. `agyLines` appears in a step's and in `total`'s JSON only when it is greater than 0, so every existing JSON is unchanged. The footnote reads, when the count of unclocked lines is `N` and `agyLines` is `K > 0`: `N Log line(s) had no clock and are not counted, except the agy tokens on K of them.`; unchanged when `K` is 0. A step whose only entries are unclocked still prints `no clock` in its table row; its agy-only tokens are in the Total's `tokens`.

- [ ] **Step 1: Failing tests** in `tests/clock.test.sh`, with dossiers written into a scratch `--dir`: `run_mixed_old_and_new_lines` — an `init.md` with an old single-model clocked line, a new clocked line with an `agy` row, and `plan`…`close` as the existing `run` fixtures do → no error; `tokens` of the step includes the agy row's `in + cached / out` as rounded in the line; `run_init_map_line_counted` — an init clocked line plus `- <date> — context map by agy · cost: codeo 1.1.1 · agy gemini-4-neon-high 20k in + 0 cached / 2k out (1k thinking, 1m04s, 2 runs)` → step `init` `clocked` 1, `unclocked` 1, `agyLines` 1, tokens = clocked line + 22 000, buckets and `wall` unchanged; `run_spec_tests_line_still_excluded` — an `implement` unclocked line with a `fable-5-2` group and an agy group adds nothing; `run_footnote_wording` — the new wording with `K > 0`, the existing wording (the `1 Log line(s) had no clock and are not counted.` assertion already in the file) with `K = 0`; `run_comment_then_compare` — `run --comment` of a dossier set with agy lines, written to a file, is accepted by `clock.sh compare --file` (its table printed, exit 0).
- [ ] **Step 2: Run** `bash tests/run.sh clock` — FAIL.
- [ ] **Step 3: Implement** the `entry()` change (two extra TSV fields: tokens to add for an agy-only unclocked line, and a 0/1 flag), the `agg` additions and the conditional `agyLines` in the `jq` that builds `$json`, and the footnote.
- [ ] **Step 4: Run** `bash tests/run.sh clock` — PASS.
- [ ] **Step 5: Commit** `scripts/clock.sh tests/clock.test.sh`.

**Proof of done:** `bash tests/run.sh clock` exits 0.

---

### Task 7: `/codeo:init`'s map line uses `--agy-only`

**Files:**
- Modify: `skills/init/SKILL.md` (the map's Log line, around line 465), `tests/init-skill.test.sh`

**Interfaces:**
- Consumes: `usage.sh <skill> --agy-only` (Task 4).

- [ ] **Step 1: Failing test** in `tests/init-skill.test.sh`: the init skill's map Log-line instruction contains `scripts/usage.sh" init --agy-only` and still says `or `cost: unavailable``; the other init Log-line instructions (the clocked ones) still use plain `usage.sh" init`.
- [ ] **Step 2: Run** `bash tests/run.sh init-skill` — FAIL.
- [ ] **Step 3: Edit** the `- <date> — context map by agy · cost:` instruction to use `usage.sh" init --agy-only`, with one sentence: the line carries only the agy rows, because the Claude tokens since the invocation are already in the clocked Log line above it.
- [ ] **Step 4: Run** `bash tests/run.sh init-skill skills inventory` — PASS. If `tests/inventory-pin.test.sh` or `tests/skills-inventory.rules.sha256` reports a changed pin for `skills/init/SKILL.md`, follow the message it prints (that file's own update procedure) and say so in the commit.
- [ ] **Step 5: Commit** `skills/init/SKILL.md tests/init-skill.test.sh` (and the pin file if it changed).

**Proof of done:** `bash tests/run.sh init-skill skills inventory` exits 0.

---

### Task 8: Documentation, changelog fragment, whole suite

**Files:**
- Modify: `docs/clock.md`, `docs/review-engine.md`, `docs/dossier.md`
- Create: `changelog.d/359.md`

**Interfaces:** none.

- [ ] **Step 1: Find what must move.** `grep -rln 'usage.sh\|agy' docs/ README.md CONTRIBUTING.md | sort` and read each hit for a sentence this change makes wrong; list the pages in the commit message.
- [ ] **Step 2: Write.** `docs/clock.md`: *The step tables* — the agy row and its label (`(<n> run(s), <duration>)`), with an example table; *The Log time part* and the `agy` lines paragraph (around line 189) — the init map line carries agy rows only, the implement spec-tests line carries Claude and agy rows; *`clock.sh run`* — which lines add tokens (a clocked line's agy rows; an unclocked line only when every group is agy), the footnote wording, `agyLines`; *Limits* — agy seconds stay in `tools`, no money, failed and timed-out runs not counted, cached-token formula and Task 1's finding (`unverified` stated as such when it is); *How a figure travels* — the agy path, as the Mermaid diagram of this plan's Architecture adjusted to the page's style. `docs/review-engine.md`: a section *What is recorded of a run* — the file and its path, the fields, that `review.sh run`'s stdout and exits are unchanged, the one-line stderr warning, what is never recorded, how a session and window select runs (point ≠ skill), and the new `Contents` row. `docs/dossier.md`: the `## Log` bullet gains one sentence about `agy` groups after the Claude ones. `changelog.d/359.md`: the three header lines as `changelog.d/427.md` has them (`Config schema: unchanged`, `Shared state: new record file under the git common directory`, `Safe to bump mid-workflow: yes`) and one bullet ending `(#359)`.
- [ ] **Step 3: Check.** `bash tests/run.sh links review-docs changelog` — PASS (the links, review-docs and changelog suites read these pages).
- [ ] **Step 4: Whole suite.** `bash tests/run.sh` — exits 0, and `bash tools/shellcheck.sh` exits 0.
- [ ] **Step 5: Commit** the docs and the fragment.

**Proof of done:** `bash tests/run.sh` and `bash tools/shellcheck.sh` both exit 0.

---

## Self-review

- **Spec coverage:** criterion 1 (stdout, exits) → Task 3 `stdout_unchanged`, `failure_records_nothing`; 2 (label, no double count) → Tasks 2–3; 3 (fingerprint, worktree) → Task 3; 4 (`usage.sh` row, same line without) → Task 4; 5 (`snap`/`table`, buckets sum) → Task 5; 6 (`run`, init map line, `compare`) → Tasks 6–7; 7 (other window/session/repo) → Tasks 2, 4, 5; 8 (`tests/run.sh`, shellcheck) → Task 8. The issue's documentation requirement → Task 8. Answers: Q1 → Tasks 4, 6, 7 (footnote wording in 6, epoch compare in 2); Q2 → Task 1 with its fallback; Q3 → Task 5.
- **Names:** `codeo_agy_runs_file`, `codeo_agy_record`, `codeo_agy_rows`, `cache_in_input`, `agyLines` and the row fields are the same in every task that uses them.

### Footprint

```
files:      lib/epoch.jq, lib/agy-rows.jq, lib/agy-runs.sh, lib/clock.jq, scripts/review.sh, scripts/usage.sh, scripts/clock.sh, skills/init/SKILL.md, tests/agy-usage.test.sh, tests/clock.test.sh, tests/usage.test.sh, tests/init-skill.test.sh, tests/agy-fixtures.test.sh, tests/wiki-fingerprint.test.sh, tests/fixtures/agy/**, tests/skills-inventory.rules.sha256, docs/clock.md, docs/review-engine.md, docs/dossier.md, changelog.d/359.md, docs/plans/2026-12-15-record-agy-tokens-duration-359.md
wiki:       none
exclusive:  skill:init
sequenced:  beside #420 — tests/wiki-fingerprint.test.sh (Q4)
```
