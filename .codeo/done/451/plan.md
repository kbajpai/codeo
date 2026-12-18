# Issue #451 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/451 |
| Branch | `fix/451-fix-usage-sh-aborting-non` |
| Updated | 2026-12-17 |

## Where this stands

Done. Q1-Q3 answered; the plan is approved and saved (unstaged) at `docs/plans/2026-12-17-usage-since-offset-ts-451.md`. Next: review and commit the plan, then `/codeo:implement`.

## Questions

### Q1 — A non-ISO `--since` to `usage.sh`: refuse it, or accept it?

**Why it matters:** the criterion allows either, and they are different code. Today the answer depends on whether an agy record file exists: without one, `usage.sh qc --since yesterday` exits 0 and prints `nothing recorded since yesterday` (the value is compared as a string against transcript timestamps, so it silently matches nothing or everything); with one, it dies with a bare `jq: error (at <unknown>): not an ISO-8601 time: yesterday`, exit 5.
**Options:**
- **A — refuse it, always (recommended).** `usage.sh` checks `--since` once, before it reads anything, with `lib/epoch.jq`. A value that is not ISO-8601 exits 1 with one line in the script's own form, `usage.sh: --since is not an ISO-8601 time: yesterday`. An offset value (`2026-01-01T02:00:00+01:00`) is accepted, and the transcript filter then compares epoch seconds instead of strings, so it means the instant it names. This changes the no-record case from a silent exit 0 to exit 1.
- **B — refuse it, with a `codeo:` prefix.** As A, but the line reads `codeo: --since is not an ISO-8601 time: yesterday`. The issue says "`codeo:`-style"; every other failure in `usage.sh` is prefixed `usage.sh:`, so this one line would differ from its neighbours.
- **C — accept it.** No check. The agy rows are left out when `--since` cannot be read (`|| agy_rows='[]'`), and the Claude part keeps its string comparison. Smallest, but `--since yesterday` goes on printing a wrong line with exit 0.

**Answer:**
A — refuse always, with the `usage.sh:` prefix; accept offset values and compare epoch seconds. (The engineer, 2026-12-17.)

### Q2 — `clock.sh snap --since <non-ISO>` dies with the same bare `jq` error: fix it here too?

**Why it matters:** the issue names `clock.sh snap` only for the offset-`ts` case, and that case already passes there (reproduced: exit 0, the agy row is counted). The non-ISO `--since` case is not in the criteria for `clock.sh`, but it is the same defect: `clock.sh snap qc --since yesterday` prints `jq: error (at <unknown>): not an ISO-8601 time: yesterday` and exits 5, with or without a record file. Fixing it adds one check and one test to `scripts/clock.sh` and `tests/clock.test.sh`, and a line to `docs/clock.md`.
**Options:**
- **A — yes, the same check in `clock.sh snap` (recommended).** One line in the form Q1 chose, prefixed `clock.sh:`; both scripts then treat `--since` alike.
- **B — no, `usage.sh` only.** The plan stays inside the criteria; the `clock.sh` case goes to `/codeo:issue` as its own issue.
- **C — no, and no issue.** The `jq` message does name the bad value; leave it.

**Answer:**
A — the same check in `clock.sh snap`, with the `clock.sh:` prefix. (The engineer, 2026-12-17.)

### Q3 — Copilot's thread on `tests/fixtures/agy/cache.sh`: fix the verdict, or leave it with a line saying why?

**Why it matters:** this is the thread intake left to be judged here. My reading is that Copilot is right. `cache.sh` prints `input-includes-cache: yes` when `cache_read_tokens > 0`, `total_tokens == input_tokens + output_tokens` and `input_tokens >= cache_read_tokens`. The recorded agy (1.5.31) leaves cache reads out of `total_tokens` anyway, so `total == input + output` holds whether or not `input_tokens` contains them: a run with 1000 input, 400 cached, 50 output, 1050 total would be recorded `yes`, and `lib/agy-rows.jq`'s `cache_in_input` would then be set wrongly from it. The recorded result (`no`) is not affected: it was decided by `cache_read_tokens` 18253 being above `input_tokens` 14842.
**Options:**
- **A — fix it: the ambiguous case is `unverified` (recommended).** The `yes` branch goes; `cache.sh` prints `no` when `cache_read_tokens > input_tokens` or `total == input + cached + output`, else `unverified`. A test runs a copy of `cache.sh` in a scratch directory against a stand-in `agy` that prints Copilot's numbers and expects `unverified`. The README row and `tests/agy-fixtures.test.sh` keep accepting `yes` in an old result file, or drop it; I would drop it, since nothing can write it any more.
- **B — leave the code, add a comment.** A line above the branch says `yes` is only as good as the assumption that `total_tokens` includes cache reads, which agy 1.5.31 contradicts. Meets the criterion's letter; a rerun can still record a wrong `yes`.

**Answer:**
A — drop the `yes` branch (the ambiguous case becomes `unverified`) and drop `yes` from the README and the fixture test. Also guard the `no` branch on `cache_read_tokens > 0` for the second run, not only on both runs being 0, so a first run with cached tokens and a second with none stays `unverified`. (The engineer, 2026-12-17.)

## Notes

**F1, reproduced** (scratch repository, one transcript, one record line; `scripts/usage.sh` at `6d7dad7`):

- Offset `ts`. A record line with `ts` `2026-01-01T03:30:00+01:00` makes `usage.sh qc` and `usage.sh qc --agy-only` exit 5 with `jq: error … date "2026-01-01T03:30:00+01:00" does not match format "%Y-%m-%dT%H:%M:%SZ"`. The cause is `usage.sh`'s own `def epoch` (line 59), applied to the agy rows' `.first` at line 64; it only strips a fraction before `Z`. `lib/agy-rows.jq` itself reads the offset correctly (it includes `lib/epoch.jq`), which is why `clock.sh snap` exits 0 on the same record. QC's reading of the line numbers was right; the fix is for `usage.sh` to include `lib/epoch.jq` and drop its copy.
- Non-ISO `--since`. With a record file, `codeo_agy_rows` fails inside `jq` (`$since | epoch` in `lib/agy-rows.jq`) and `set -e` ends `usage.sh` with the bare `jq` line. Without a record file nothing reads `--since` as a time, and the script exits 0. Q1 decides which way this goes.
- Whatever Q1's answer, the plan keeps the Claude part of the line when the agy rows cannot be read for any other reason (an unreadable record file): `codeo_agy_rows … || agy_rows='[]'` with one `usage.sh:` warning on stderr. My call, not asked.

**Calls made without a question** (say so if any is wrong):

- F2. `cached-sample.json` is cut to `usage`, `duration_seconds` and `num_turns`, as intake said, and `cache.sh` writes it that way (`jq '{usage, duration_seconds, num_turns}'` in place of `cp`), so a rerun cannot put the path and the conversation id back. `tests/agy-fixtures.test.sh` gains checks for no `/home/` path and no `conversation_id`; the README row stops saying "as agy printed it".
- F3. `docs/handoff.md` → "The log carries the cost" says agy rows follow the Claude groups. F4. The `codeo_agy_record` comment in `lib/agy-runs.sh` says one `printf` in append mode is best-effort for a short line, not a strict POSIX or NFS atomicity guarantee. The engineer's instruction (2026-12-17): do not cite pipe-buffer size, `PIPE_BUF` is for pipes and FIFOs, not regular files.
- One pull request, one plan under `docs/plans/`, no reference doc. No `engineering:architecture` pass: no technology choice is being made.

**Other workflows in flight** (`inflight.sh --except 451`): #403, #421, #433 and #452 are all at `init` with no footprint and no changed files, so there is nothing to compare yet. #421 ("speed up split tests doctor") may come to touch `tests/`; `overlap.sh` is run on the written footprint at the hand-off.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-usage-since-offset-ts-451.md` (unstaged, approved 2026-12-17) |
| Shape | Executable plan under `docs/plans/`; no reference doc, no `engineering:*` pass (no technology choice) |

**Decisions.** Q1: refuse a non-ISO `--since` always, `usage.sh:` prefix, accept offsets, compare epoch seconds (rejected: `codeo:` prefix; accepting it). Q2: the same check in `clock.sh snap`, `clock.sh:` prefix (rejected: `usage.sh` only; a separate issue). Q3: drop the `yes` verdict in `cache.sh`; `no` only when the second run has `cache_read_tokens > 0` and (cached above input or total sums the cache), else `unverified` (rejected: a comment only). Calls without a question: unreadable record file gives one warning and the agy rows are left out; `cached-sample.json` is cut to `usage`, `duration_seconds`, `num_turns` and `cache.sh` writes it so; the F4 comment says best effort, no pipe-buffer size; one pull request.

**Tasks.** 1 `usage.sh` (shared `lib/epoch.jq`, up-front check, guard), 2 `clock.sh snap` check, 3 `cache.sh` verdict and `tests/agy-cache-verdict.test.sh`, 4 fixture and README, 5 `lib/agy-runs.sh` comment, `docs/handoff.md`, `docs/clock.md`, `changelog.d/451.md`, 6 the whole suite and shellcheck.

**Documentation the plan moves:** `docs/handoff.md` (agy rows in the cost line, the `--since` rule), `docs/clock.md` (the `--since` rule), `tests/fixtures/agy/README.md`, `changelog.d/451.md`. No wiki module.

**Intake questions resolved:** F1's cause is reproduced (`usage.sh`'s own narrow `epoch`, `scripts/usage.sh:59`/`:64`; a non-ISO `--since` fails inside `lib/agy-rows.jq` only when a record file exists); the Copilot thread is judged right and fixed in Task 3. No `/codeo:issue` filed. `overlap.sh 451` printed nothing.

### Footprint

```
files:      scripts/usage.sh, scripts/clock.sh, lib/agy-runs.sh, tests/agy-usage.test.sh, tests/clock.test.sh, tests/agy-cache-verdict.test.sh, tests/agy-fixtures.test.sh, tests/fixtures/agy/cache.sh, tests/fixtures/agy/cached-sample.json, tests/fixtures/agy/README.md, docs/handoff.md, docs/clock.md, changelog.d/451.md, docs/plans/2026-12-17-usage-since-offset-ts-451.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-17 — Q1-Q3 raised · cost: codeo 1.3.0 · 2m · fable-5-2 90k in + 883k cached / 10k out · time: model 1m45s · tools 0m10s · network 0m02s · engineer 0m00s · idle 0m00s · wall 1m57s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-usage-since-offset-ts-451.md · cost: codeo 1.3.0 · 27m · fable-5-2 95k in + 1.1M cached / 12k out · sonnet-5-5 129k in + 1.5M cached / 24k out · time: model 4m27s · tools 0m15s · network 0m28s · engineer 21m38s · idle 0m00s · wall 26m48s · on linux-x86_64
