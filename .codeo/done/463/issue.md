# Issue #463 — issue

## Questions

None. The engineer supplied a complete brief; filed as drafted and approved.

## Notes

- 2026-12-17 — duplicate search found no open issue (closed: #244, #351, #359). Labels: enhancement, priority: medium (default rubric line). No Issue Types in this repo.

## Outcome

Filed as https://github.com/kbajpai/codeo/issues/463 and put in Backlog.

## Draft

### Description

Every workflow step (`/codeo:init`, `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`) currently prints ~20 lines of Markdown tables in chat (a 6-row vertical Performance table with progress bars plus a multi-row Tokens table), cluttering every turn and question stop. Meanwhile, `/codeo:close`'s GitHub issue comment (`clock.sh run <N> --comment`) shows only a single total token figure per step, without the per-model breakdown that the dossiers' `## Log` lines already record.

### Motivation / Context

Intermediate turns and question stops should stay compact by default without losing observability. Dossier `## Log` lines already record full bucket timings and per-model token counts (including `agy` rows added in #359), so the per-model breakdown can be aggregated once at `/codeo:close` in a collapsible `<details>` block on the GitHub issue comment, while per-step chat output and close comments become configurable.

### Key Requirements

1. **Config keys in `.codeo/config.json`** (all optional; registered in `lib/config-keys.tsv` and documented in `docs/configuration.md`; invalid values fail closed with exit 1 and a `clock.sh:` message):
   - `clock.chat`: `"off"` | `"summary"` | `"step"` (default: `"summary"`):
     - `"off"`: print no clock tables in chat at any step.
     - `"summary"`: print nothing in chat during `init`, `plan`, `implement`, and `qc`; print the workflow summary (`clock.sh run <N>`) once at `/codeo:close` (merged, abandoned, or stashed).
     - `"step"`: print the compact per-step table on every step, plus the workflow summary at `/codeo:close`.
   - `clock.comment`: `"off"` | `"summary"` (default: `"summary"`):
     - `"off"`: skip posting the workflow total comment on the GitHub issue at `/codeo:close`.
     - `"summary"`: post the workflow total comment at `/codeo:close` (now including the collapsible per-model Tokens table).
   - `clock.stepTokens`: boolean (default: `false`): only applies when `clock.chat` is `"step"`; when `true`, includes the per-model Tokens table below the compact time row in chat.
   - Regardless of config, `clock.sh snap` and dossier `## Log` lines always record full time and per-model token data.

2. **Compact per-step table (`clock.sh table`):**
   - Renders as a 4-line horizontal bucket table with wall time and total tokens in the header (no progress bars):
     - Header: `**⏱️ \`/codeo:<skill>\` · <wall>** · 🪙 **<total>**`
     - Single horizontal row with columns `🧠 Model | 🛠️ Tools | 🌐 Network | 🙋 Engineer | 💤 Idle` (adding `❓ Unmeasured` only when an unmeasured remainder exists).
   - Includes the per-model Tokens table below it only when `clock.stepTokens` is `true` (omitting **All models** when only one model ran).
   - Respects `clock.chat` (prints nothing when `off` or `summary`) unless `--force` is passed for manual CLI inspection.

3. **Close summary with collapsible per-model Tokens (`clock.sh run <N>` / `--comment`):**
   - Aggregates `in`, `cached`, `out`, and `total` per model across all counted `## Log` entries (including #359's `agy` rows and `agy`-only unclocked lines).
   - Adds a collapsible `<details><summary>🪙 Tokens by model (<total>)</summary>...</details>` table (`Model | In | Cached | Out | Total`) below the workflow-total table.
   - Omits the **All models** row when only one model appears; omits the `<details>` block altogether when no token figures were recorded.
   - `clock.sh run --json` and `<!-- codeo-clock {...} -->` remain backward-compatible with `clock.sh compare`.

### Acceptance Criteria

- [ ] `.codeo/config.json` supports `clock.chat` (`off` | `summary` | `step`, default `summary`), `clock.comment` (`off` | `summary`, default `summary`), and `clock.stepTokens` (boolean, default `false`); keys are registered in `lib/config-keys.tsv` and `docs/configuration.md`, and invalid values fail cleanly with a `clock.sh:` error.
- [ ] `clock.sh table` renders the 4-line horizontal bucket table (with `❓ Unmeasured` only when present, and per-model Tokens only when `clock.stepTokens` is `true`), prints nothing when `clock.chat` is `off` or `summary` unless `--force` is passed, and never alters dossier `## Log` recording.
- [ ] `clock.sh run <N> --comment` includes a collapsible `<details>` per-model Tokens table aggregated from counted `## Log` entries (including `agy` rows and `agy`-only lines, omitting **All models** on single-model runs and omitting the block when there are no tokens), while keeping `clock.sh compare` compatibility intact.
- [ ] `/codeo:close` respects `clock.chat` (printing the workflow summary in chat for `summary`/`step` and skipping it for `off`) and `clock.comment` (posting the issue comment for `summary` and skipping it for `off`).
- [ ] `docs/clock.md`, `docs/configuration.md`, `skills/*/SKILL.md`, `tests/clock.test.sh`, and `tests/clock-skills.test.sh` are updated, and `bash tests/run.sh` + `bash tools/shellcheck.sh` pass.

### Out of Scope

- Posting per-step clock comments on GitHub issues (`clock.comment: "step"`).
- Changing `clock.sh snap` bucket math, `usage.sh` Log line format, or adding money/pricing figures.
- Splitting main vs. subagent counts in the close summary (dossier `## Log` lines already group by model).

### Reference

- `scripts/clock.sh`, `lib/clock.jq`, `lib/config-keys.tsv`, `docs/clock.md`, `docs/configuration.md`, `skills/close/SKILL.md`
- Related issues: #244, #359 (merged), and open clock follow-ups #393 and #451 (note in `docs/clock.md` that `clock.comment: "off"` excludes those issues from `clock.sh compare` without `--file`).
