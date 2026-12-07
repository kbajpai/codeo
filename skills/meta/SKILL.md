---
name: meta
description: Show the record of the host that created this container or sandbox — the machine, its OS, CPUs, memory, container engine and network. Trigger on "which machine is this", "host info", "meta", "where is this container running".
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:meta has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

# Meta

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/meta.sh"` from anywhere.
Report its output verbatim, then end with the closing block (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`) and nothing else. Read the template with the Read tool, not with a Bash command. The next goal is nothing further: the engineer carries on with whatever they were doing.
