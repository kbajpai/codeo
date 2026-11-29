# Issue #243 — issue

## Outcome

Filed as #243 (enhancement, priority: low) after the engineer approved the draft with the snapshot note kept.

## Log

- 2026-11-29 — filed #243 · cost: unavailable

## Problem statement

`/codeo:meta` shows the host record in a format that is hard to scan. `scripts/meta.sh` prints a heading, then one `Label: value` line per fact (13 facts, from `show()` at `scripts/meta.sh:62`), a possible "Captured after creation" warning line, then a staleness paragraph. The skill reports that output verbatim. The engineer wants the facts shown as a table. No existing issue covers this. #223 built the feature, and #227 and #232 closed its leftovers.

## Questions

### Q1 — Where the table is produced
`meta.sh` is the only producer, and the skill prints its output verbatim. Should the table be:
- **A.** a Markdown table printed by `meta.sh`. It renders in Claude's chat, but a raw terminal run shows pipes;
- **B.** aligned plain-text columns printed by `meta.sh`. They read the same everywhere but don't render as a chat table;
- **C.** Markdown by default, with a flag for plain lines (or the reverse)?
**Answer:** A — Markdown table.

### Q2 — Columns
- **A.** two columns, `Fact | Value`, with the staleness paragraph kept below as now;
- **B.** three columns, `Fact | Value | Likely stale`, marking LAN IP, Wi-Fi, Host OS and Engine, which replaces the paragraph?
**Answer:** B — `Fact | Value | Likely stale`.

### Q3 — The lines around the facts
The heading, the "Captured after creation: yes — …" warning and the "No host record: …" messages: should they stay as prose outside the table (my default), or should the warning become a row?
**Answer:** keep as prose.

### Q4 — Scope
Is anything beyond `/codeo:meta`'s display in scope, such as the host record file `~/.codeo-host` (key=value) or other host scripts? My default is display only, with the record format unchanged.
**Answer:** display only.

## Draft

**Title:** Show /codeo:meta's host record as a Markdown table with a "Likely stale" column
**Issue Type:** none (user-owned repository has no Issue Types)
**Labels:** `enhancement`
**Priority:** `priority: low` (rubric: polish nobody is waiting on)
**Open at the gate:** the one-line "snapshot, not a live reading" note that stays after the staleness paragraph goes (Q2 B) is my reading of Q2. Confirm it, or drop the note.

Body: as presented in the conversation (scratchpad meta-body.md), copied in at filing.
