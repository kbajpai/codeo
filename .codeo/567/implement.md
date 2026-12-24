# Issue #567 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/567 |
| Branch | `feat/567-parse-antigravity-agy-transcripts-scripts` |
| Updated | 2026-12-23 |

## Where this stands

Implemented and verified on `4aa255c`. Next is `/codeo:qc`.

## Questions

None.

## Notes

## Outcome

**Built.**
- `lib/agy-transcript.sh`: resolves active `agy` parent transcripts (`ANTIGRAVITY_TRANSCRIPT_PATH`, hook-recorded `<git common dir>/codeo/agy-transcripts.tsv`, or `ANTIGRAVITY_APP_DATA_DIR` / `~/.gemini/antigravity-cli` / `~/.gemini/antigravity` brain directories), discovers subagent transcripts (hook-recorded, sibling `subagents/*.jsonl`, or referenced `conversationId`), locates skill invocation timestamps, and parses JSONL tolerating corrupt lines.
- `lib/clock-agy.jq`: partitions `agy` transcript events into the five `clock.sh` buckets (`model`, `tools`, `network`, `engineer`, `idle`) and `tokens` rows (`main`, `subagents`, `agy`, `all`), handling parent top-level token fields and subagent nested usage schemas, skipping model-response lines omitting token fields.
- `scripts/usage.sh` and `scripts/clock.sh`: wired `agy` host-mode parsing while preserving 100% of Claude Code behavior in `claude` mode.
- `hooks/live-signal.sh`: records `transcriptPath` from `agy` hook payloads best-effort.
- `tests/agy-transcript.test.sh` and `changelog.d/567.md`.

**Build.** Suite `shell`, build command `true`: exit 0.

**Test evidence.** On `4aa255c`: `bash tools/shellcheck.sh` exit 0, `bash tests/env-docs.test.sh` exit 0, `bash tests/agy-transcript.test.sh` exit 0, `bash tests/usage.test.sh` exit 0, `bash tests/agy-usage.test.sh` exit 0, `bash tests/clock.test.sh` exit 0, `bash tests/clock-skills.test.sh` exit 0, `bash tests/live-signal.test.sh` exit 0, plus live smoke test against an actual `agy` `transcript_full.jsonl` (`codeo 1.7.0 · 350m · gemini-4-neon-high 766k in + 35M cached / 134k out`).

## Log

- 2026-12-23 — implemented #567 (`4aa255c`), checks green · cost: unavailable · time: unavailable
