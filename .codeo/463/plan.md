# Issue #463 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/463 |
| Branch | `feat/463-make-clock-performance-token-output` |
| Updated | 2026-12-17 |

## Where this stands

Round 1. The issue, `scripts/clock.sh`, `lib/clock.jq`, `docs/clock.md`, `docs/configuration.md`, `lib/config-keys.tsv`, the five workflow skills' clock steps and both clock tests are read. The issue settles the three keys, their values and defaults, the shape of the compact step table and the columns of the per-model table. Three things it leaves open change what gets built: Q1-Q3. Nothing is drafted until they are answered.

## Questions

### Q1 — What does the per-model token table look like in chat at `/codeo:close`?

**Why it matters:** the issue puts the collapsible `<details>` block under the workflow total for both `clock.sh run <N>` (what the chat summary prints) and `--comment` (what GitHub gets). GitHub collapses `<details>`; a terminal chat does not, and may show the tags as text. The answer decides whether `run` has one renderer or two, and what the engineer sees once per workflow under `clock.chat: summary`.
**Options:**
- **A — plain in chat, collapsible on GitHub (recommended).** `clock.sh run <N>` prints the workflow total, then `**🪙 Tokens by model (<total>)**` and the `Model | In | Cached | Out | Total` table with no HTML. `--comment` wraps the same table in `<details><summary>🪙 Tokens by model (<total>)</summary>`. Two renderings of one table; nothing in chat depends on HTML.
- **B — `<details>` in both.** One renderer, exactly as the issue is worded. In a terminal the tags may print as text around the table.
- **C — per-model table only on GitHub.** The chat summary is the workflow total table alone; the per-model rows are in the issue comment. Shortest chat, but with `clock.comment: off` the per-model figures are shown nowhere unless someone runs `clock.sh run <N> --comment` by hand.

**Answer:**

### Q2 — Where does the decision to print or post live: in `clock.sh`, or in `/codeo:close`'s text?

**Why it matters:** `clock.sh table` gates itself (the issue says so), so the four step skills only change from "print the tables" to "print what it prints, if anything". `/codeo:close` is different: it must print the summary or not (`clock.chat`) and post the comment or not (`clock.comment`) at three ends (merged, stashed, abandoned). The answer decides the new `clock.sh` surface, the close one-liners that `tests/clock-skills.test.sh` pins, and whether a bad value can ever lead to a post.
**Options:**
- **A — `clock.sh` decides (recommended).** A new mode `clock.sh run <N> --state <s> --chat` prints the chat summary, or nothing when `clock.chat` is `off`. `clock.sh run <N> --comment` prints nothing when `clock.comment` is `off`; `--force` overrides either, as it does for `table`, for manual use and for `compare --file`. Plain `clock.sh run <N>` and `--json` are never gated. The close one-liner posts only when the body is not empty (`… --comment >"$BODY" && [[ -s "$BODY" ]] && … issue comment …`). An invalid value makes `clock.sh` exit 1 before anything is printed, so nothing is posted. The skill text carries no condition of its own.
- **B — a `clock.sh setting <chat|comment|stepTokens>` verb, and the skill decides.** It prints the validated value with the default applied; `/codeo:close` reads it and skips the print or the post in prose, at each of the three ends. Smaller change to `run`, but the rule is written three times in the skill, and each must also say what to do when the verb fails.
- **C — the skill reads `config.sh get .clock.chat` itself.** No new `clock.sh` surface; the defaults and the valid values are then restated in the skill, and nothing validates them at close.

**Answer:**

### Q3 — Does the posted record (`--json`, and the `<!-- codeo-clock {...} -->` line) carry the per-model figures?

**Why it matters:** `clock.sh compare` reads that record. It checks only the fields it uses, so a new field does not break it, in either direction (an old `compare` reads a new record, a new `compare` reads an old one). With the field, the per-model table is rendered from the record and a later tool can read it back; without it, the table exists only as Markdown and the record is unchanged byte for byte. It is a change to shared state either way the changelog must name.
**Options:**
- **A — yes, one added field (recommended).** `models: [{model, input, cached, output, total}]`, one entry per model label as the Log lines spell it (`fable-5-2`, `agy gemini-4-neon-high`), sorted Claude models first, then agy; absent when no token figures were recorded. `total` and `steps` are untouched, and the per-model totals add up to `total.tokens`.
- **B — no, Markdown only.** The record keeps its present shape; the per-model sums are computed for the table and not kept.

**Answer:**

## Notes

- 2026-12-17 — calls made without a question, each stated in the draft for review at the gate:
  - `clock.sh` reads `clock.*` from `.codeo/config.json` under the git top level of the current directory. No repository or no config file means the defaults (`summary`, `summary`, `false`); a config that is not valid JSON, or a value outside the allowed set, is exit 1 with a `clock.sh:` line. The check runs for `table` and for the gated `run` modes, never for `snap` or `log`, so the Log line is always written.
  - `table --force` overrides `clock.chat` only: the per-model table still follows `clock.stepTokens`.
  - When `clock.chat` hides the step table, the `clock: unavailable — …` line is hidden with it; the Log line's ` · time: unavailable` still records the failure.
  - `/codeo:close`'s question and overlap stops print the step table only under `step`; the workflow summary is printed only at the three ends.
  - One pull request. A plan under `docs/plans/`, no separate reference doc: `docs/clock.md` and `docs/configuration.md` are the standing pages and each gets a documentation task. The changelog entry is `changelog.d/463.md`.
- 2026-12-17 — footprint, as far as it is known before the draft: `scripts/clock.sh`, `lib/config-keys.tsv`, `lib/env.sh` (the key list in its header), `docs/clock.md`, `docs/configuration.md`, `docs/dossier.md`, `docs/handoff.md`, `skills/{init,plan,implement,qc,close}/SKILL.md`, `tests/clock.test.sh`, `tests/clock-skills.test.sh`, `tests/fixtures/clock/**`, `changelog.d/463.md`. Exclusive: `skill:init`, `skill:plan`, `skill:implement`, `skill:qc`, `skill:close`.
- 2026-12-17 — `inflight.sh --except 463`: #455, #456 and #457 are each at `init`, waiting on their own plan questions, with `changed: none` and no footprint yet. There is nothing to compare, which is not the same as no overlap: `overlap.sh` runs at the hand-off, once this footprint is committed.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-17 — Q1-Q3 raised · cost: codeo 1.2.0 · 3m · fable-5-2 139k in + 1.4M cached / 13k out · time: model 2m28s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m40s · on linux-x86_64
