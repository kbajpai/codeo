---
name: doctor
description: Check that codeo is ready in this project — config, the plugin pin and its allow-list (`plugin-allow`), the config keys, GitHub login and scopes, board, the branch ruleset (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`), suite commands and dependencies — and report every failure. Trigger on "check codeo", "codeo doctor", "doctor", "is codeo set up", "why does codeo fail".
model: haiku
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:doctor has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required.

# Doctor

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --markdown` from the project root (or `bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --team --markdown` when invoked with `--team` to verify GitHub Org 2FA, team memberships/permissions, `CODEOWNERS` role mappings, and token scopes against `team.roles`). The output is a table with one row per check: ✅ passed or informational, ⚠️ could not be verified (read the detail), ❌ failed.
Report its output verbatim, then end with the closing block and nothing else. The closing block is written out here; `docs/handoff.md → Closing block` defines it, and it is not to be read.

```
---
**Done:** <what this run did, in plain words>
**Next goal:** <the one outcome to reach next, and the skill that gets there>
**Steps:**
1. <the first action — the exact command to run>
2. <the action after it>
```

- **Done** is one to three short sentences. The table goes above the rule, not inside it.
- **Next goal** is one sentence naming the outcome, not the command.
- **Steps** are two to five numbered actions; the first is an exact command. No step is "decide what to do".
- If the script exits zero, the goal is filing or starting an issue: the first step is `/codeo:issue` or `/codeo:init #<N>`.
- If it exits non-zero, say so, and make the goal fixing the failures: one step per ❌ row the table named, ending with re-running `/codeo:doctor`; when more than four rows fail, group them so the list stays within five steps.
