# Issue #476 — issue

| | |
|---|---|
| Draft | `new-457-gate-queue-leftovers.kbajpai` |
| Updated | 2026-12-18 |

## Where this stands

Called by `/codeo:triage` (run 2026-12-18, Q2, with Q6's `gate.mode` empty-string doctor finding and the `codeo gate status` wording folded in). One leftovers issue chosen by the engineer. Checked on `main`: the doctor row is skipped when `gate.mode` is empty, `gate.sh --help` still says "the later tasks add the gates", the host command's exit 1 is overloaded, the permission read at `gate.sh:394` is treated as a refusal. The rest is taken from QC's wording. At the review gate.

## Questions

None.

## Notes

- Excluded on purpose: N8, N19, N23, N26, N27 and the other #467 wording items.
- #473 is in flight and covers different defects; the issue says so.

## Draft

**Title:** Close the queue, signal, doctor and documentation leftovers from #457

**Labels:** `bug`, `documentation`. **Priority:** `priority: medium` (workarounds exist; a moved PR or stuck script is rare).

**Body:** /tmp/claude-1000/s/635329261056/scratchpad/i-457/body-with-section.md

## Outcome

Filed as #476 with labels bug, documentation, priority: medium, approved by the engineer at the review gate.

## Log

- 2026-12-18 — drafted from /codeo:triage Q2; at the review gate.
- 2026-12-18 — approved and filed as #476.
