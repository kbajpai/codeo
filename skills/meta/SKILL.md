---
name: meta
description: Show live container, sandbox or checkout context and the record of the host that created it — runtime, resources, checkout state, image freshness, machine, OS, CPUs, memory, container engine and network. Pass --verbose or --full for workspace/disk, uptime/TZ, git identity, auth/SSH presence, project config and CLI/tool versions. Trigger on "which machine is this", "host info", "meta", "where is this container running".
model: haiku
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:meta has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required.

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
- **Next goal** is `nothing further` on a healthy container, sandbox, or host checkout (`Host checkout:` with `### This checkout, now` and `### This host, now` is informational, not a missing-record error); only when `Image freshness` shows `❌` (mismatch) or a container/sandbox `No host record:` line names a recovery command should that rebuild or recovery command become the goal and step 1.
- **Steps** is one step: the exact command when an action was flagged, otherwise the default step above, unchanged.
- **Terminal sandbox note:** when `meta.sh` runs inside a restricted agent terminal sandbox (where host files, Docker socket, or network interfaces are hidden and `meta.sh` prints its terminal sandbox `Note:`), keep the output verbatim and do not treat masked readings (`Host name: sandbox`, `gh: not configured`, `Engine: unknown`, `LAN IP: unknown`) as host misconfigurations; running `codeo meta --verbose` in a regular host terminal reads the underlying host directly.
