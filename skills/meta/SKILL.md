---
name: meta
description: Show the record of the host that created this container or sandbox — the machine, its OS, CPUs, memory, container engine and network. Trigger on "which machine is this", "host info", "meta", "where is this container running".
model: haiku
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:meta has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

# Meta

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/meta.sh"` from anywhere. The output is a host snapshot table plus a live table (or, on a host checkout, a host table plus a checkout table).
Report its output verbatim, then end with the closing block and nothing else. The closing block is written out here; `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block` defines it, and it is not to be read.

```
---
**Done:** <what this run did, in plain words>
**Next goal:** nothing further
**Steps:**
1. Carry on with what you were doing; run /codeo:meta again to re-read the live facts.
```

- **Done** is one to three short sentences. The tables go above the rule, not inside it.
- **Next goal** is always `nothing further`; the engineer carries on with whatever they were doing.
- **Steps** is the one step above, unchanged.
