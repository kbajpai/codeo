# Issue #359 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/359 |
| Branch | `feat/359-record-agy-tokens-duration-review` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Branch `feat/359-record-agy-tokens-duration-review` cut off `main` at `e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-15 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/359 — Record agy tokens and duration from review.sh run and include them in usage.sh and clock.sh |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/359-record-agy-tokens-duration-review` off `main` at `e10ce4b` |
| Board | Ready → In progress |

**Problem.** `review.sh run` prints only agy's `.structured_output` and drops its `duration_seconds`, `num_turns` and `usage` (tokens). `usage.sh` and `clock.sh snap` read only the Claude Code transcript, so a review, context map, spec-test or wiki run by agy adds no tokens to a dossier's `## Log` line or to the clock tables, and its seconds count as ordinary tool time. The issue asks that each successful agy run keep its model label, duration, turns and tokens in a per-repository record outside git, `.codeo/` and the working tree, tagged with time, review point and session, and that `usage.sh`, `clock.sh snap/table/run` and the docs read and report it without double-counting `thinking_tokens`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A successful `review.sh run` still prints only the structured output on stdout, and a failed run still exits with its existing code.
- [ ] Model label resolves cleanly when `agy`'s JSON omits `.model` (configured model, else `agy`) and when it includes `.model`; `thinking_tokens` is not double-counted in totals.
- [ ] `wiki.sh fingerprint-check` still passes after `review.sh run wiki` (no writes under `.codeo/` or the working tree), and a `review.sh run map` invoked from a linked worktree is visible to `usage.sh init` in the main checkout.
- [ ] After a stubbed `agy` run inside a skill's window, `usage.sh <skill>` prints a cost line with an `agy` model row, and prints the same line as before when no `agy` run happened.
- [ ] `clock.sh snap <skill>` and `clock.sh table` show an `agy` row in the Tokens table, with its input, cached and output figures and its duration, and the five time buckets still sum to the wall time.
- [ ] `clock.sh run <N>` accepts dossiers whose Log lines mix old single-model lines and new lines with `agy` rows, includes the `agy` tokens in the totals (with explicit, tested handling for `init`'s post-snapshot `agy map` line), and `clock.sh compare` accepts the resulting `run --comment` records.
- [ ] A run outside a skill's window, from another session, or from another repository is not counted in that skill's line.
- [ ] `bash tests/run.sh` passes with a stub `agy` fixture and no live calls, and `shellcheck` is clean.

**Out of scope.** Moving agy's runtime out of the `tools` bucket into `model`, or changing the five-bucket model. Money or price figures. Reading native agy session transcripts when whole skills run inside agy (a separate issue).

**Open at intake.** Whether `clock.sh run` adds tokens from cost-only agy Log lines (such as `init`'s post-snapshot `context map by agy` line) without adding them to `clocked` / time sums, or leaves unclocked lines out of token totals too (noting `implement`'s `spec tests by agy` line would otherwise be double-counted against its final clocked snapshot); and whether agy's `input_tokens` includes or excludes `cache_read_tokens`, to be verified on a live cached run. `/codeo:plan` settles both.

## Log

- 2026-12-15 — initialized: branch feat/359-record-agy-tokens-duration-review off main at e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad · cost: codeo 1.1.1 · 0m · sonnet-5-5 131k in + 754k cached / 2k out · time: model 0m17s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
