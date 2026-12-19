---
name: meta
description: Show live container, sandbox or checkout context and the record of the host that created it — runtime, resources, checkout state, image freshness, machine, OS, CPUs, memory, container engine and network. Pass --verbose or --full for workspace/disk, uptime/TZ, git identity, auth/SSH presence, project config and CLI/tool versions. Trigger on "which machine is this", "host info", "meta", "where is this container running".
model: haiku
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:meta has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

# Meta

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/meta.sh"` from anywhere. If the engineer passes `--verbose` or `--full` (or asks for full/verbose details, tool versions, or workspace/auth info), run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/meta.sh" --verbose` instead. The output is a live table (`### This container, now`, `### This sandbox, now`, or `### This checkout, now`) followed by the host table (`### Host that created this container`/`sandbox`, or `### This host, now` on a host checkout).
Report its output verbatim, then end with the closing block and nothing else. The closing block is written out here; `${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block` defines it, and it is not to be read.

```
---
**Done:** <one short sentence stating what was read, without recapping the table rows>
**Next goal:** <nothing further, or the single recovery/rebuild goal when the output flagged an action>
**Steps:**
1. <the exact rebuild/recovery command when flagged; otherwise: Carry on with what you were doing; run `/codeo:meta --verbose` for tool versions and workspace details, or `/codeo:meta` again to re-read the live facts.>
```

- **Done** is one short sentence. The tables go above the rule, not inside it; do not re-summarize their values.
- **Next goal** is `nothing further` when everything looks healthy; if `Image freshness` shows `❌` (mismatch) or `No host record:` named a recovery command, make that rebuild or recovery command the goal and step 1.
- **Steps** is one step: the exact command when an action was flagged, otherwise the default step above, unchanged.
