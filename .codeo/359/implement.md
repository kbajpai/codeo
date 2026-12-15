# Issue #359 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/359 |
| Branch | `feat/359-record-agy-tokens-duration-review` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 done: all 8 plan tasks are built and reviewed, the whole suite and `tools/shellcheck.sh` pass. Next: `/codeo:qc`.

## Questions

None.

## Notes

- The plan's task text said agy's table cells read `9.9k … 10.9k`; the existing whole-thousands rounding (`n`) is unchanged, so the cells read `10k … 11k`. Ruling taken at the pre-flight scan.

## Outcome

Plan: `docs/plans/2026-12-15-record-agy-tokens-duration-359.md`, built through `superpowers:subagent-driven-development` (sonnet implementer and reviewer per task, one whole-branch review, one fix wave, one scoped re-review).

**Built (commits `2866be5` … `a69c248`).**
- Task 1: `tests/fixtures/agy/cache.sh`, `cached-sample.json`, `cache-result.txt`: a live check (agy 1.5.31) found `input_tokens` does **not** include `cache_read_tokens` (input 14842, cache read 18253) and agy's `total_tokens` leaves the cache out, so `input-includes-cache: no`.
- Task 2: `lib/epoch.jq` (moved out of `lib/clock.jq`), `lib/agy-rows.jq` (the one token formula, `cache_in_input` false), `lib/agy-runs.sh` (`codeo_agy_runs_file`, `codeo_agy_rows`), `-L lib` in `scripts/clock.sh`.
- Task 3: `codeo_agy_record`, called by `review.sh run` on success only; a record failure is one stderr line, never a changed stdout or exit code.
- Task 4: `usage.sh` prints agy rows after the Claude groups and takes `--agy-only`; rows carry a `first` field for the elapsed minutes.
- Task 5: the snapshot's `tokens` has the agy rows (scope `agy`), `clock.sh table` prints them as `<model> (<n> run(s), <m>m <ss>s)`.
- Task 6: `clock.sh run` counts the tokens of an unclocked line only when every group on it is an agy group (`agyLines` in the JSON when above 0, new footnote wording); the unstamped `cost: agy …` form is counted too.
- Task 7: `skills/init/SKILL.md`'s map Log line uses `usage.sh init --agy-only`.
- Task 8: `docs/clock.md`, `docs/review-engine.md`, `docs/dossier.md`, `changelog.d/359.md`.

**Documentation pages changed:** `docs/clock.md`, `docs/review-engine.md`, `docs/dossier.md`.

**Build result:** the configured suite `shell` has `build: true`, which exits 0. The whole `bash tests/run.sh` and `bash tools/shellcheck.sh` exit 0 (run by the last task and again by the fix wave); this skill did not grade beyond the build.

**Deviations from the plan.**
- Table and cost-line figures use the existing rounding (`10k`, `11k`), not `9.9k`, `10.9k` as the plan's expected text said.
- The reader's rows carry a `first` field (earliest run time) that `usage.sh` needs; the snapshot drops it.
- Task 2's implementer wrote code before its failing test (RED shown by hiding the library); every later task was test-first.
- `docs/handoff.md` says `tokens per model, subagents included`, which now omits agy runs. The plan names no task for that page, so it is left unchanged (a one-sentence edit was made and reverted to keep `overlap.sh --outside 359` clean): a plan gap for `/codeo:qc` to weigh.
- Review parked, not fixed: a non-ISO `--since` makes `usage.sh` abort when a record file exists; `usage.sh` keeps a local `epoch` beside `lib/epoch.jq`; `cached-sample.json` holds a `/home/dev/.gemini/...` path; the footnote's agy count covers only steps that have both clocked and unclocked lines.
- The footprint was not changed; `overlap.sh --outside 359` prints nothing.

## Log

- 2026-12-15 — implemented: 8 plan tasks built and reviewed, build passes · cost: codeo 1.1.1 · 68m · sonnet-5-5 1.4M in + 27.3M cached / 183k out · time: model 68m16s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 68m28s · on linux-x86_64
