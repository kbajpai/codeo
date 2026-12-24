# Issue #567 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/567 |
| Branch | `feat/567-parse-antigravity-agy-transcripts-scripts` |
| Updated | 2026-12-23 |

## Where this stands

Planned and approved for unattended overnight execution. Next is `/codeo:implement`.

## Questions

None.

## Notes

- Based on Spike #362 A15 findings and live `transcript_full.jsonl` structure (`created_at`, `type`, `source`, `model`, `input_tokens`, `cache_read_tokens`, `output_tokens`, `tool_calls`).
- Per-tool approval waits are not recorded separately in `transcript_full.jsonl`; documented honestly in `lib/clock-agy.jq` without fabricating splits.

## Outcome

**Decided.**
- Add `lib/agy-transcript.sh` to resolve active `agy` parent transcripts (`ANTIGRAVITY_TRANSCRIPT_PATH`, hook-recorded `<git common dir>/codeo/agy-transcripts.tsv`, or `ANTIGRAVITY_APP_DATA_DIR` / `~/.gemini/antigravity-cli` / `~/.gemini/antigravity` brain paths), discover subagent transcripts (hook-recorded, sibling `subagents/*.jsonl`, or referenced `conversationId`), detect skill invocation timestamps, and safely parse JSONL lines ignoring corrupt entries.
- Add `lib/clock-agy.jq` to partition `agy` transcript events into the existing `clock.sh` snapshot schema (`model`, `tools`, `network`, `engineer`, `idle`, `unmeasured`, `tokens`), handling both parent top-level token fields and subagent nested usage schemas, and skipping model-response lines that omit token fields.
- Wire `agy` mode into `scripts/usage.sh`, `scripts/clock.sh`, and `hooks/live-signal.sh` (recording `transcriptPath` best-effort), preserving 100% of Claude Code behavior in `claude` mode.
- Add `tests/agy-transcript.test.sh` and `changelog.d/567.md`.

### Footprint

```
files:      lib/agy-transcript.sh, lib/clock-agy.jq, scripts/usage.sh, scripts/clock.sh, hooks/live-signal.sh, tests/agy-transcript.test.sh, changelog.d/567.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-23 — planned inline for #567 · cost: unavailable · time: unavailable
