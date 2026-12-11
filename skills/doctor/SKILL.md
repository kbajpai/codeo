---
name: doctor
description: Check that codeo is ready in this project — config, the plugin pin and its allow-list (`plugin-allow`), the config keys, GitHub login and scopes, board, the branch ruleset (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `ruleset-claims`), suite commands and dependencies — and report every failure. Trigger on "check codeo", "codeo doctor", "doctor", "is codeo set up", "why does codeo fail".
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:doctor has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

# Doctor

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh" --markdown` from the project root; the output is a table (✅ passes, ❌ fails). The table has twenty checks that always print and six that print only in some places: `priority-labels`, `containers`, `tools`, `agy`, `image` and `wiki` (`wiki` when `wiki.publish` is true; informational and always ok).
Report its output verbatim, then end with the closing block (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`) and nothing else. Read the template with the Read tool, not with a Bash command. If every check passes, the next goal is filing or starting an issue (`/codeo:issue`, `/codeo:init #<N>`). If it exits non-zero, say so, and make the goal fixing the failures it named, one step each, ending with re-running `/codeo:doctor`.
