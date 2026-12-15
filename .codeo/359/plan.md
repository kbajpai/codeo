# Issue #359 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/359 |
| Branch | `feat/359-record-agy-tokens-duration-review` |
| Updated | 2026-12-15 |

## Where this stands

Done. Q1-Q4 answered; the plan is approved and saved (unstaged) at `docs/plans/2026-12-15-record-agy-tokens-duration-359.md`; the `skill:init` lease is held. Next: review and commit the plan, then `/codeo:implement`.

## Questions

### Q1 — How does `clock.sh run` count the agy tokens of `/codeo:init`'s context map line?

**Why it matters:** this is the question intake left open. The two cost-only agy lines differ. `/codeo:implement`'s `spec tests by agy` line is written mid-invocation, so the step's final clocked line (same window, later end) already holds its agy row: counting the cost-only line too would double it. `/codeo:init`'s `context map by agy` line is written after init's snapshot, so no clocked line ever holds the map's tokens: skipping it loses them. Its Claude figures, though, are cumulative since the invocation and repeat the clocked line's. `clock.sh run` cannot tell the two lines apart by position (a later resume line may follow the map line) or by time (a Log line carries only a date). The answer decides whether `skills/init/SKILL.md` changes (which adds the `skill:init` lease to the footprint) and what rule `run` applies.
**Options:**
- **A — an agy-only cost line (recommended).** `usage.sh` gains `--agy-only`, which prints the version stamp and the agy rows alone. `/codeo:init` writes the map line with it. `clock.sh run` adds the tokens of a cost-only line only when every model group on it is an agy row; it adds no time, and the line still counts as `unclocked`. `implement`'s line keeps its Claude rows and stays out, as today. The rule is general and reads off the line itself. Cost: one edit to `skills/init/SKILL.md` and its skill test; map lines written before this change keep being skipped.
- **B — a rule for the step.** No skill change. In step `init` only, `clock.sh run` adds the agy rows of a cost-only line and ignores its Claude rows. Smaller, but the rule names a step and would be wrong for any later cost-only agy line in another step.
- **C — leave cost-only lines out.** No tokens from any line without a time part, as today; `docs/clock.md` says the map's agy tokens are in the Log line but not in the workflow total. Smallest; the total stays short by one map run.

**Answer:**
Option A (`usage.sh --agy-only` for init's map line; `clock.sh run` counts tokens on cost-only lines only when every row is `agy`). Also update the `clock.sh run` unclocked footnote wording so it doesn't say token-counted agy lines weren't counted, and compare `agy-runs.jsonl` `ts` by epoch seconds in `usage.sh` (matching `lib/clock.jq`).

### Q2 — May the build send two short prompts to a live agy to settle whether `input_tokens` includes `cache_read_tokens`?

**Why it matters:** the issue requires this to be verified on a cached run before the formula is fixed, and `ok-sample.json` cannot show it (`cache_read_tokens` is 0). agy is installed and signed in in this container (`review.sh status`: `installed=yes`, `sign-in=yes`). With a yes, the plan gets one task that adds a procedure beside `capture.sh` (the same short schema prompt run twice, no repository content, nothing but that prompt sent to Google), records `cached-sample.json` and a `cache-result.txt` with the finding in `tests/fixtures/agy/`, and the formula follows the finding: fresh input is `input_tokens − cache_read_tokens` when cached tokens are inside `input_tokens`, else `input_tokens` as it stands. If the second run reports no cached tokens either, the task records that and falls back to option B's assumption, marked unverified. With a no, the plan has no live task.
**Options:**
- **A — yes, run it during `/codeo:implement` (recommended).** The task is the first one, so every later task builds on the recorded finding.
- **B — no live run; assume cached tokens are inside `input_tokens`.** That is how Google's API reports them (`cachedContentTokenCount` is part of `promptTokenCount`). `docs/clock.md` and the fixtures README say the assumption is unverified.
- **C — you run it yourself** and paste agy's JSON from the second run here; the plan then states the finding as fact.

**Answer:**
Option A (run the two short live prompts during `/codeo:implement` with no repo content, falling back to Option B if `cache_read_tokens` stays 0).

### Q3 — Where does agy's duration go in the Tokens table?

**Why it matters:** the criterion asks for the agy row "with its input, cached and output figures and its duration". The table is printed by every step, so its shape is yours to choose; the two forms need different code in `clock.sh table` and different text in `docs/clock.md`.
**Options:**
- **A — in the row's label (recommended).** The five columns stay as they are for every run without agy:

  ```
  | Model | Input | Cached | Output | Total |
  |---|--:|--:|--:|--:|
  | fable-5-2 | 96k | 1.2M | 18k | 1.3M |
  | agy gemini-4-neon-high (2 runs, 1m 04s) | 20k | 0 | 2k | 22k |
  | **All models** | **116k** | **1.2M** | **20k** | **1.3M** |
  ```
- **B — a sixth column, `Time`**, filled only on agy rows and `–` on the others. Always present, so every step's table changes shape.
- **C — a sixth column only when the snapshot has an agy row.**

**Answer:**
Option A (put run count and duration in the Model label, with proper singular/plural `1 run` / `2 runs` and summing `duration_seconds` floats before rounding).

### Q4 — #420 also changes `tests/wiki-fingerprint.test.sh`: proceed, sequence after it, or re-scope?

**Why it matters:** the approved plan's Task 3 adds one case, `fingerprint_survives_agy_run`, to `tests/wiki-fingerprint.test.sh`. #420 (`fix/420-fix-flaky-8-second-timing`, assignee kbajpai, at `plan`, plan `docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md`) plans changes to the same file, so the two branches may conflict there on merge. The overlap is `glob:tests/wiki-fingerprint.test.sh`; no `exclusive` resource is involved.
**Options:** proceed and coordinate (recommended: Task 3 adds one self-contained case at the end of the file, so a conflict would be small and mechanical, and `/codeo:close` re-grades after a moved base) · sequence after #420 · re-scope (move the fingerprint case into `tests/agy-usage.test.sh`, which drops the overlap; the fingerprint criterion is still proved there by running `wiki.sh fingerprint-check`).

**Answer:**
Proceed and coordinate — keep the new test case at the end of `tests/wiki-fingerprint.test.sh` and reconcile with #420 at merge time if needed.

## Notes

Calls made without a question. Each is open to correction in an answer above.

- **Where the record lives.** One file per repository, `<git common dir>/codeo/agy-runs.jsonl` (`git rev-parse --git-common-dir`), one JSON line appended per successful run: `ts` (UTC, when agy returned), `point`, `session` (`CLAUDE_CODE_SESSION_ID`, read before agy's environment is stripped; empty when unset), `model`, `duration_seconds`, `num_turns` and agy's `usage` object as agy printed it. The formula is applied when the file is read, not when it is written, so a later correction needs no migration. A linked worktree shares the common directory, so init's scratch-worktree map run is visible from the main checkout; nothing is written under `.codeo/` or the working tree. Outside a git repository nothing is recorded.
- **A record that cannot be written never fails the review.** `review.sh run` prints one `codeo:` warning on stderr and still prints the structured output and exits 0. Failed and timed-out runs are not recorded.
- **Which runs a line counts.** Same repository (the file), same session, and `ts` inside the window: from the skill's invocation to now for `usage.sh`, to `CODEO_CLOCK_NOW` for `clock.sh snap`. A run with no session id is recorded and counted by nobody.
- **The model label** is `agy <model>`: agy's `.model` when present, else `review.agy.model`, else nothing, giving plain `agy`. The `agy` prefix is what marks a row as agy's wherever a line or a table is read back.
- **The cost line's agy row** is `agy <model> <in> in + <cached> cached / <out> out (<n> thinking, <duration>, <k> run(s))`, one row per label, after the Claude rows. Thinking tokens are shown and never added: they are already inside `out`. The parenthesis holds no ` · ` and no `in + … cached / … out` text, so `clock.sh run`'s existing pattern reads the row unchanged. With no agy run in the window the line is byte-for-byte today's.
- **The snapshot** gains one row per agy label in `tokens`, scope `agy`, with `duration`, `runs` and `thinking` beside the five existing fields, and the `all` row includes them. `clock.sh log` and the five buckets are untouched: agy's seconds stay in `tools`.
- **`clock.sh run --json`** keeps its shape; `tokens` simply includes the agy rows of the lines it counts, so `clock.sh compare` reads the records as before.
- **No pruning** of the record file: one short line per agy run.
- **One pull request.** Output shape: a plan under `docs/plans/`, with documentation tasks for `docs/clock.md` and `docs/review-engine.md`; no separate reference document.
- **Other workflows in flight** (`inflight.sh`): #402, #416 and #420 are all at `init` with no footprint and no changed files yet, so there is nothing to compare; `overlap.sh` runs again once this plan's footprint is committed.
- The `engineering:system-design` and `engineering:architecture` skills are not installed here; their structure is applied directly in the draft.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-15-record-agy-tokens-duration-359.md` (unstaged, approved by the engineer) |
| Shape | an executable plan under `docs/plans/` (8 checkbox tasks, TDD, a proof of done each); no separate reference document, since there is no standing architectural choice beyond the plan's Decisions table |
| Documentation moved | `docs/clock.md`, `docs/review-engine.md`, `docs/dossier.md` (Task 8); no wiki module, so no wiki page |

**Decisions.**
- Each successful `review.sh run` appends one raw JSON line to `<git common dir>/codeo/agy-runs.jsonl`: outside git, `.codeo/` and the working tree, shared by linked worktrees. Rejected: `.codeo/` (fingerprint, deleted scratch worktree), per-worktree `.git/`.
- Runs are matched to a skill by session and time window, not by review point. The token formula is applied when read, by one jq filter (`lib/agy-rows.jq`); `thinking_tokens` is shown and never added. Rejected: computing at write time, mapping point to skill.
- Time is untouched: agy seconds stay in `tools`; the duration is shown beside the tokens only.
- Q1 (A): `usage.sh <skill> --agy-only` for init's map line; `clock.sh run` counts an unclocked line's tokens only when every group on it is an agy group, with a reworded footnote and `agyLines` in the JSON when above 0; `ts` compared by epoch seconds through a shared `lib/epoch.jq`. Rejected: a rule naming step `init` (B), leaving cost-only lines out (C).
- Q2 (A): Task 1 runs two short live prompts with no repository content and records the finding; falls back to "cached tokens are inside `input_tokens`", marked unverified, if `cache_read_tokens` stays 0. Rejected: assuming without a run (B), the engineer running it (C).
- Q3 (A): the agy row's Model label carries `(<n> run(s), <duration>)`, durations summed as floats before rounding; the five columns stay. Rejected: a sixth `Time` column (B, C).
- Q4: overlap with #420 on `tests/wiki-fingerprint.test.sh`: proceed and coordinate. Task 3's one new case goes at the end of the file; reconcile at merge if needed. Rejected: sequence after #420, re-scope the case into `tests/agy-usage.test.sh`.

**Intake questions resolved here:** both items left open at intake. Cost-only agy Log lines: tokens counted only when every group is agy (Q1). Whether `input_tokens` includes `cache_read_tokens`: settled by Task 1's live run, with the stated fallback.

### Footprint

```
files:      lib/epoch.jq, lib/agy-rows.jq, lib/agy-runs.sh, lib/clock.jq, scripts/review.sh, scripts/usage.sh, scripts/clock.sh, skills/init/SKILL.md, tests/agy-usage.test.sh, tests/clock.test.sh, tests/usage.test.sh, tests/init-skill.test.sh, tests/agy-fixtures.test.sh, tests/wiki-fingerprint.test.sh, tests/fixtures/agy/**, tests/skills-inventory.rules.sha256, docs/clock.md, docs/review-engine.md, docs/dossier.md, changelog.d/359.md, docs/plans/2026-12-15-record-agy-tokens-duration-359.md
wiki:       none
exclusive:  skill:init
sequenced:  beside #420 — tests/wiki-fingerprint.test.sh (Q4)
```

## Log

- 2026-12-15 — Q1-Q3 raised (engineering:system-design and engineering:architecture unavailable; structure applied directly) · cost: codeo 1.1.1 · 2m · fable-5-2 121k in + 1.1M cached / 11k out · time: model 1m55s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m06s · on linux-x86_64
- 2026-12-15 — Q4 raised (overlap with #420 on tests/wiki-fingerprint.test.sh); plan approved and saved, lease skill:init taken · cost: codeo 1.1.1 · 32m · fable-5-2 127k in + 1.2M cached / 12k out · sonnet-5-5 168k in + 1.2M cached / 32k out · time: model 6m00s · tools 0m31s · network 0m00s · engineer 25m19s · idle 0m00s · wall 31m50s · on linux-x86_64
- 2026-12-15 — planned: docs/plans/2026-12-15-record-agy-tokens-duration-359.md (engineering:system-design and engineering:architecture unavailable; structure applied directly) · cost: codeo 1.1.1 · 46m · fable-5-2 127k in + 1.2M cached / 12k out · sonnet-5-5 171k in + 1.8M cached / 35k out · time: model 6m26s · tools 0m40s · network 0m00s · engineer 39m17s · idle 0m00s · wall 46m23s · on linux-x86_64
