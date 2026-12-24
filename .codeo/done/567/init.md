# Issue #567 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/567 |
| Branch | `feat/567-parse-antigravity-agy-transcripts-scripts` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Initialized on `feat/567-parse-antigravity-agy-transcripts-scripts`, cut from `main` at `70ff944f5344e5a7e5b267beaca835860dca473d`. Nothing is open; next is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — started unattended overnight per engineer's `/goal` instruction to finish all Ready issues.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/567 — Parse Antigravity (agy) transcripts in scripts/usage.sh and scripts/clock.sh |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/567-parse-antigravity-agy-transcripts-scripts` off `main` at `70ff944f5344e5a7e5b267beaca835860dca473d` |
| Board | Ready → In progress |

**Problem.** `scripts/usage.sh` and `scripts/clock.sh` only read Claude Code transcripts under `~/.claude/projects`, so workflows running natively in `agy` mode degrade to `cost: unavailable` / `time: unavailable`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] In `agy` host mode with fixture `transcript_full.jsonl` (parent and subagent), `scripts/usage.sh <step>` prints a valid `cost: codeo <ver> · ...` line with token totals and per-model breakdown.
- [ ] In `agy` host mode, `scripts/clock.sh snap`, `log`, and `table` produce valid time-bucket snapshots and dossier log lines without reading `~/.claude/`.
- [ ] Missing or malformed `agy` transcripts degrade cleanly without failing the workflow step.
- [ ] All existing `usage.test.sh`, `clock.test.sh`, `agy-usage.test.sh`, and `tests/run.sh` suites pass.

**Out of scope.** Parsing Antigravity Desktop App GUI-only SQLite databases if not present in `agy` CLI transcripts; changing Claude Code transcript parsing or existing dossier log formats.

**Open at intake.** None.

## Log

- 2026-12-23 — initialized: branch feat/567-parse-antigravity-agy-transcripts-scripts off main at 70ff944f5344e5a7e5b267beaca835860dca473d · cost: unavailable · time: unavailable
