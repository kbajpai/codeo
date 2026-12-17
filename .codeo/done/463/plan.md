# Issue #463 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/463 |
| Branch | `feat/463-make-clock-performance-token-output` |
| Updated | 2026-12-17 |

## Where this stands

Round 3 planned (send-back from qc.md round 2): Tasks 12-14 are in the plan file, which stays unstaged for the engineer. Nothing is open. Next: `/codeo:implement`.

## Questions

### Q1 — What does the per-model token table look like in chat at `/codeo:close`?

**Why it matters:** the issue puts the collapsible `<details>` block under the workflow total for both `clock.sh run <N>` (what the chat summary prints) and `--comment` (what GitHub gets). GitHub collapses `<details>`; a terminal chat does not, and may show the tags as text. The answer decides whether `run` has one renderer or two, and what the engineer sees once per workflow under `clock.chat: summary`.
**Options:**
- **A — plain in chat, collapsible on GitHub (recommended).** `clock.sh run <N>` prints the workflow total, then `**🪙 Tokens by model (<total>)**` and the `Model | In | Cached | Out | Total` table with no HTML. `--comment` wraps the same table in `<details><summary>🪙 Tokens by model (<total>)</summary>`. Two renderings of one table; nothing in chat depends on HTML.
- **B — `<details>` in both.** One renderer, exactly as the issue is worded. In a terminal the tags may print as text around the table.
- **C — per-model table only on GitHub.** The chat summary is the workflow total table alone; the per-model rows are in the issue comment. Shortest chat, but with `clock.comment: off` the per-model figures are shown nowhere unless someone runs `clock.sh run <N> --comment` by hand.

**Answer:**
Option A — plain **🪙 Tokens by model (<total>)** table in chat (clock.sh run --chat / plain run), collapsible <details> wrapper on GitHub (--comment).

### Q2 — Where does the decision to print or post live: in `clock.sh`, or in `/codeo:close`'s text?

**Why it matters:** `clock.sh table` gates itself (the issue says so), so the four step skills only change from "print the tables" to "print what it prints, if anything". `/codeo:close` is different: it must print the summary or not (`clock.chat`) and post the comment or not (`clock.comment`) at three ends (merged, stashed, abandoned). The answer decides the new `clock.sh` surface, the close one-liners that `tests/clock-skills.test.sh` pins, and whether a bad value can ever lead to a post.
**Options:**
- **A — `clock.sh` decides (recommended).** A new mode `clock.sh run <N> --state <s> --chat` prints the chat summary, or nothing when `clock.chat` is `off`. `clock.sh run <N> --comment` prints nothing when `clock.comment` is `off`; `--force` overrides either, as it does for `table`, for manual use and for `compare --file`. Plain `clock.sh run <N>` and `--json` are never gated. The close one-liner posts only when the body is not empty (`… --comment >"$BODY" && [[ -s "$BODY" ]] && … issue comment …`). An invalid value makes `clock.sh` exit 1 before anything is printed, so nothing is posted. The skill text carries no condition of its own.
- **B — a `clock.sh setting <chat|comment|stepTokens>` verb, and the skill decides.** It prints the validated value with the default applied; `/codeo:close` reads it and skips the print or the post in prose, at each of the three ends. Smaller change to `run`, but the rule is written three times in the skill, and each must also say what to do when the verb fails.
- **C — the skill reads `config.sh get .clock.chat` itself.** No new `clock.sh` surface; the defaults and the valid values are then restated in the skill, and nothing validates them at close.

**Answer:**
Option A — clock.sh owns the gating (run --chat and run --comment, both overridable with --force, plain run and --json ungated). In /codeo:close's one-liner, guard the post with if [[ -s "$BODY" ]]; then ... github.sh issue comment <N> "$BODY"; fi (before rm -f "$BODY") so a skipped post under clock.comment: "off" exits 0 cleanly rather than looking like a failure.

### Q3 — Does the posted record (`--json`, and the `<!-- codeo-clock {...} -->` line) carry the per-model figures?

**Why it matters:** `clock.sh compare` reads that record. It checks only the fields it uses, so a new field does not break it, in either direction (an old `compare` reads a new record, a new `compare` reads an old one). With the field, the per-model table is rendered from the record and a later tool can read it back; without it, the table exists only as Markdown and the record is unchanged byte for byte. It is a change to shared state either way the changelog must name.
**Options:**
- **A — yes, one added field (recommended).** `models: [{model, input, cached, output, total}]`, one entry per model label as the Log lines spell it (`fable-5-2`, `agy gemini-4-neon-high`), sorted Claude models first, then agy; absent when no token figures were recorded. `total` and `steps` are untouched, and the per-model totals add up to `total.tokens`.
- **B — no, Markdown only.** The record keeps its present shape; the per-model sums are computed for the table and not kept.

**Answer:**
Option A — add models: [{model, input, cached, output, total}] (Claude models first, then agy; omitted when no tokens recorded) to --json and <!-- codeo-clock {...} -->, preserving full clock.sh compare compatibility. Notes look good — just make sure an invalid clock.* config error from clock.sh is still surfaced in chat, and check tests/readme.test.sh (known_keys) and docs/first-workflow.md for the footprint.

### Q4 — #455 also edits `docs/configuration.md`: proceed alongside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` reports `#455` and `glob:docs/configuration.md`. #455 (branch `feat/455-add-cross-cutting-agy-pr`, assignee kbajpai, at `plan`, waiting on `/codeo:implement`) adds a `review.agy` row to that page's "Models and checks" table; this plan adds three `clock.*` rows to the same table (Task 1). Both are row insertions, so a merge conflict is likely but small, and the second to merge resolves it by keeping both rows. Nothing else overlaps: #455's other files are `scripts/review.sh`, `docs/review-engine.md` and its tests, and neither plan has an exclusive resource in common (#455 has none).
**Options:**
- **A — proceed and coordinate (recommended).** Keep Task 1 as written, and put the three `clock.*` rows after the `ci.requiredChecks` row so the insertions sit at different places; the later merge keeps both. `sequenced:` records `beside #455 — docs/configuration.md (Q4)`.
- **B — sequence after #455.** Start `/codeo:implement` only once #455 is merged, then rebase. No conflict, but this plan waits on a plan that itself waits on its own implement.
- **C — re-scope.** Drop the `docs/configuration.md` task from this plan and document the keys in `docs/clock.md` alone. This breaks the issue's acceptance criterion that the keys are documented in `docs/configuration.md`, and `tests/readme.test.sh` would fail on the missing rows, so it is not recommended.

**Answer:**
A — proceed and coordinate

### Q5 — #457 also has `docs/skills.md` in its footprint: proceed and coordinate, sequence after it, or re-scope?

**Why it matters:** `/codeo:qc` round 1 sent this change back because `docs/skills.md` (lines 83, 121, 158, 193, 231) still says every step prints its time and token tables and that close always posts the workflow total; the fix needs that page in this footprint. `overlap.sh` now reports `#457` with `glob:docs/skills.md`. #457 (branch `feat/457-add-codeo-gate-local-serialized`, assignee kbajpai) is at `plan` (working) and has changed only its own plan file so far. This round rewords one clause in each of five "Writes" bullets; #457 adds a gate command, so its edits to the page are most likely elsewhere, but its lines are not written yet.

**Options:**
- **A — proceed and coordinate (recommended).** Reword only the clock clause inside those five bullets, touching nothing else on the page. If #457 edits the same bullets, the second to merge resolves a one-sentence conflict.
- **B — sequence after #457.** No conflict, but #457 is still planning; this change would wait on it with QC already passed on the code.
- **C — re-scope.** Leave `docs/skills.md` out and file a follow-up issue. The page stays untrue under the default settings after the merge, and QC's blocking finding F1 stands, so the engineer would have to accept that at the next QC round.

**Answer:**
Q5 – A (proceed and coordinate)


## Notes

- 2026-12-17 — Q4 was answered by the engineer in the conversation ("A — proceed and coordinate then /codeo:plan") and transcribed under its **Answer:**.
- 2026-12-17 — Q1-Q3 were answered by the engineer in the conversation, not in this file; the skill transcribed their words verbatim under each **Answer:**.
- 2026-12-17 — calls made without a question, each stated in the draft (`.codeo/463/plan-draft.md`) for review at the gate:
  - `clock.sh` reads `clock.*` from `.codeo/config.json` under the git top level of the current directory (the directory itself when there is no repository). No file means the defaults (`summary`, `summary`, `false`); invalid JSON, a `clock` that is not an object or a value outside the allowed set is exit 1 with a `clock.sh:` line, before any output. The check covers all three keys wherever one is read (`table`, `run --chat`, `run --comment`), never `snap`, `log`, plain `run` or `--json`, so the Log line is always written.
  - Failures stay visible (answer to the engineer's note on Q3): a skill prints `clock: unavailable — <line>` whenever `snap` or `table` exits non-zero, whatever `clock.chat` says, so an invalid `clock.*` value reaches the chat. This replaces the earlier idea of hiding that line under `off` and `summary`.
  - `table --force` overrides `clock.chat` only; the per-model table still follows `clock.stepTokens`. `--force` never skips validation.
  - The compact table is exactly four lines (heading, header row, separator, row) with no blank line; percentages and bars are dropped with the old table. This relies on the renderer accepting a table straight after a paragraph line (GitHub does); if the chat renderer does not, add the blank line.
  - `/codeo:close` prints the step table (under `step`) and then the workflow summary at its three ends only; its other exits print the step table alone.
  - One pull request, one plan under `docs/plans/`, no separate reference doc: `docs/clock.md` and `docs/configuration.md` are the standing pages and get their own tasks. The changelog entry is `changelog.d/463.md`.
- 2026-12-17 — engineer's note on Q3, followed: `tests/readme.test.sh` (`known_keys`) and `docs/first-workflow.md` are in the footprint, as are `docs/handoff.md` and `lib/env.sh`. `docs/dossier.md` is not: the Log line format does not change.

- 2026-12-17 — `inflight.sh --except 463`: #455, #456 and #457 are each at `init` with `changed: none` and no footprint yet; nothing to compare. `overlap.sh` runs at the hand-off, once this footprint is committed.

- 2026-12-17 — round 2 (send-back from qc.md round 1): the round 1 footprint block was removed from `## Outcome` and replaced by the draft below, which adds `docs/skills.md` and `docs/benchmark-issue.md`. `overlap.sh --outside 463` printed nothing.

- 2026-12-17 — round 3 (send-back from qc.md round 2): the round 2 footprint block was removed from `## Outcome` and replaced by the one below, which adds `docs/skills-inventory.md` and `tests/fixtures/skills-inventory.rules.sha256` (F7); `overlap.sh --outside 463` is run before it is committed.

## Outcome

**Plan:** `docs/plans/2026-12-17-clock-chat-comment-settings-463.md` (saved; committed at the engineer's request). **Shape:** a plan under `docs/plans/`, no separate reference doc; `docs/clock.md` and `docs/configuration.md` are the standing pages and get their own tasks. Seven tasks: register the keys; `clock.sh table` settings, gating and the compact table; `clock.sh run` per-model tokens, `--chat`, `--force`, gated comment; the five skills; documentation; changelog; whole-suite proof.

**Decisions.** Q1 A: plain Tokens-by-model table in chat, `<details>` only in the issue comment. Q2 A: `clock.sh` owns the gating (`table`, `run --chat`, `run --comment`; `--force` overrides; plain `run` and `--json` ungated); `/codeo:close` posts only when the body is not empty. Q3 A: `models` added at the top level of `--json` and the record. Q4 A: proceed beside #455, the `clock.*` rows go last in the "Models and checks" table. An invalid `clock.*` value stops `clock.sh` with a `clock.sh:` line, and a skill prints `clock: unavailable — <line>` whatever `clock.chat` says.

**Rejected.** `<details>` in chat; a `setting` verb or `config.sh get` in the skills; Markdown-only token figures; sequencing after #455; dropping the `docs/configuration.md` task.

**Documentation the plan changes.** `docs/clock.md`, `docs/configuration.md`, `docs/handoff.md`, `docs/first-workflow.md`. No wiki module. No intake question was resolved here; no `/codeo:issue` filed; the `engineering` skills were not used (no new component or technology choice).

### Round 2
2026-12-17
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-12-17-clock-chat-comment-settings-463.md`, with a new "Round 2" section (Tasks 8-11) appended; Tasks 1-7 are unchanged and built. The plan file stays unstaged for the engineer's review.

**Decisions.** Q5 A: proceed beside #457 on `docs/skills.md`, rewording only the clock clause in five Writes bullets. F1 (blocking, the plan's: `docs/skills.md` was never named) is Task 8; F2-F5 (stale or incomplete wording in the benchmark recipe, `docs/clock.md`, `docs/first-workflow.md`, the `clock.comment` row, the skills' question-stop sentences) are Task 9; F6 (an empty token list printed a bare table header) is Task 10; Task 11 is the whole-suite proof.

**Rejected.** Sequencing after #457 (it is still planning); leaving `docs/skills.md` out with a follow-up issue (the page would stay untrue under the defaults and F1 would stand).

**Documentation the plan changes.** `docs/skills.md` and `docs/benchmark-issue.md` (new this round), `docs/clock.md`, `docs/first-workflow.md`, `docs/configuration.md`. No wiki module.

### Round 3
2026-12-17
(send-back from qc.md round 2)

**Plan:** `docs/plans/2026-12-17-clock-chat-comment-settings-463.md`, with a new "Round 3" section (Tasks 12-14) added; Tasks 1-11 are unchanged and built. The plan file stays unstaged for the engineer's review.

**Decisions.** F7 (blocking, the plan's: `docs/skills-inventory.md` and its pin were never named) is Task 12: reword `[close-20]` so the post happens only when the body is not empty and the summary is gated by `clock.chat`, then re-pin with `bash tests/inventory.test.sh --update`. F8 (`docs/clock.md` says `table` is silent only under `off`), F9 (`log` and `table` now reject extra arguments; kept, recorded in the changelog and pinned by a test) and F10 (an empty config reads as the defaults; documented and pinned) are Task 13. Task 14 is the whole-suite proof.

**Rejected.** Reverting the stricter argument parsing for F9 (nothing passes extras, and the usage line is the clearer failure); leaving the inventory out with a follow-up issue (the rule index would stay untrue under `clock.comment: off`).

**Documentation the plan changes.** `docs/skills-inventory.md` (new this round), `docs/clock.md`, `changelog.d/463.md`. No wiki module.

### Footprint

```
files:      scripts/clock.sh, lib/config-keys.tsv, lib/env.sh, skills/init/SKILL.md, skills/plan/SKILL.md, skills/implement/SKILL.md, skills/qc/SKILL.md, skills/close/SKILL.md, docs/clock.md, docs/configuration.md, docs/handoff.md, docs/first-workflow.md, docs/skills.md, docs/benchmark-issue.md, docs/skills-inventory.md, tests/fixtures/skills-inventory.rules.sha256, tests/clock.test.sh, tests/clock-skills.test.sh, tests/readme.test.sh, tests/fixtures/clock/**, changelog.d/463.md, docs/plans/2026-12-17-clock-chat-comment-settings-463.md
wiki:       none
exclusive:  skill:init, skill:plan, skill:implement, skill:qc, skill:close
sequenced:  beside #455 — docs/configuration.md; the clock.* rows go after the ci.requiredChecks row (Q4); beside #457 — docs/skills.md; only the clock clause in five Writes bullets is reworded (Q5)
```

## Log

- 2026-12-17 — Q1-Q3 raised · cost: codeo 1.2.0 · 3m · fable-5-2 139k in + 1.4M cached / 13k out · time: model 2m28s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m40s · on linux-x86_64
- 2026-12-17 — plan saved to docs/plans/2026-12-17-clock-chat-comment-settings-463.md; Q4 raised (overlap with #455) · cost: codeo 1.2.0 · 13m · fable-5-2 143k in + 1.9M cached / 15k out · haiku-5-5 139k in + 178k cached / 733 out · sonnet-5-5 185k in + 1.9M cached / 30k out · time: model 6m32s · tools 0m31s · network 0m10s · engineer 5m27s · idle 0m00s · wall 12m40s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-clock-chat-comment-settings-463.md · cost: codeo 1.2.0 · 0m · sonnet-5-5 1k in + 624k cached / 3k out · time: model 0m16s · tools 0m00s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m25s · on linux-x86_64
- 2026-12-17 — Q5-Q5 raised (round 2; overlap with #457 on docs/skills.md) · cost: codeo 1.2.0 · 1m · fable-5-2 203k in + 888k cached / 4k out · time: model 0m44s · tools 0m20s · network 0m12s · engineer 0m00s · idle 0m00s · wall 1m16s · on linux-x86_64
- 2026-12-17 — round 2 draft written (.codeo/463/plan-draft.md), awaiting approval; Q5 answered · cost: codeo 1.2.0 · 1m · sonnet-5-5 56k in + 1.6M cached / 6k out · time: model 0m42s · tools 0m07s · network 0m11s · engineer 0m00s · idle 0m00s · wall 1m00s · on linux-x86_64
- 2026-12-17 — planned round 2: docs/plans/2026-12-17-clock-chat-comment-settings-463.md (Tasks 8-11) · cost: codeo 1.2.0 · 2m · sonnet-5-5 59k in + 2.4M cached / 10k out · time: model 1m04s · tools 0m17s · network 0m15s · engineer 0m13s · idle 0m00s · wall 1m49s · on linux-x86_64
- 2026-12-17 — round 3 draft written (.codeo/463/plan-draft.md), awaiting approval; no question raised · cost: codeo 1.2.0 · 2m · fable-5-2 168k in + 1.2M cached / 8k out · time: model 1m17s · tools 0m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m36s · on linux-x86_64
- 2026-12-17 — planned round 3: docs/plans/2026-12-17-clock-chat-comment-settings-463.md (Tasks 12-14) · cost: codeo 1.2.0 · 6m · fable-5-2 172k in + 1.4M cached / 9k out · sonnet-5-5 173k in + 404k cached / 3k out · time: model 1m51s · tools 0m19s · network 0m12s · engineer 3m41s · idle 0m00s · wall 6m03s · on linux-x86_64
